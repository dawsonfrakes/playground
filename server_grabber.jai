//
// The grabber: whoever holds the right button carries the prop that they look at, until they let go. The left button
// throws it, and the wheel brings it nearer. A prop is every entity that says so, those of the map as well.
//

GRAB_REACH :: 6.0;     // metres from the eyes
CARRY_NEAR :: 1.9;
CARRY_FAST :: 14.0;    // metres in a second. Also the most that it has when somebody lets go

grab_waits: [MAX_PLAYERS] bool;    // the button has to come up first

// Who carries this, or -1
holder_of :: (which: int) -> int {
    for * players  if it.connected && it.held == which  return it_index;
    return -1;
}

let_go :: (who: int) {
    held := players[who].held;
    players[who].held = -1;
    if held >= 0  entities[held].glow = 0;
}

grabber_tick :: (player: *Player, who: int) {
    input := *inputs[who];
    way   := direction_of(player.yaw, player.pitch);
    eye   := eye_of(player);

    if !(input.buttons & .AIM) {
        grab_waits[who] = false;
        let_go(who);
        return;
    }

    if player.held < 0 {
        if grab_waits[who]  return;
        hit := cast_ray(entities, eye, way, GRAB_REACH);
        if hit.entity < 0 || !entities[hit.entity].prop || holder_of(hit.entity) >= 0  return;
        player.held = xx hit.entity;
        armed[hit.entity] = 0;
        entities[hit.entity].glow = 0.12;    // so that one sees that it is held
        play_sound_at(find_sound("knock"), entities[hit.entity].position, 16, 0.35, 1.4);
    }

    e := *entities[player.held];
    if !e.active || !e.prop { let_go(who); return; }

    if input.buttons & .ATTACK {
        e.velocity = player.velocity + way*CARRY_FAST;
        if e.explosive  armed[player.held] = xx (who + 1);    // it blows up where it hits something
        play_sound_at(find_sound("throw"), eye, 20, 0.6, 0.8);
        let_go(who);
        grab_waits[who]  = true;
        last_throw[who] = ticks + 12;    // the same press must not throw a ball as well
        return;
    }

    // Quickly to where it should be, but never through anything. If it is stuck far away, it is lost.
    near := CARRY_NEAR + max(e.size.x, e.size.y, e.size.z)*0.25;
    off  := eye + way*clamp(input.carry, near, GRAB_REACH) - e.position;
    if length(off) > GRAB_REACH + 2 { let_go(who); grab_waits[who] = true; return; }
    e.velocity = off*12;
    fast := length(e.velocity);
    if fast > CARRY_FAST  e.velocity = e.velocity*(CARRY_FAST/fast);
    fall(player.held, .{gravity = 0, bounce = 0, rub = 0});
}
