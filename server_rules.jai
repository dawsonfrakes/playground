//
// The rules. This only runs on the server, and is never sent to the players.
//

Ball :: struct {
    thrown_at: s64;
    bounces:   s32;
}

balls:       [MAX_ENTITIES] Ball;
last_throw:  [MAX_PLAYERS] s64;
last_build:  [MAX_PLAYERS] s64;

server_start :: () {
    for 1..12  place_coin();
    round = 1;
}

// Something with a model that is in the way. It is drawn as high as `size` says, and collides as a box of that size.
make_model :: (name: string, at: Vector3, size: Vector3) -> int {
    which := make_entity(.BOX, at, size, .{1, 1, 1, 1});
    if which >= 0  entities[which].model = find_model(name);
    return which;
}

// Something with a model that one can walk through
make_scenery :: (name: string, at: Vector3, high: float) -> int {
    which := make_model(name, at, .{0, high, 0});
    if which >= 0  entities[which].solid = false;
    return which;
}

// Its number, or -1
make_crate :: (at: Vector3) -> int {
    crate := make_model("crate", at, .{1, 1, 1});
    if crate >= 0  entities[crate].prop = true;
    return crate;
}

// The same for a barrel that blows up when a ball hits it
make_barrel :: (at: Vector3) -> int {
    barrel := make_model("barrel_explosive", at, .{0.62, 0.9, 0.62});
    if barrel >= 0 { entities[barrel].prop = true; entities[barrel].explosive = true; }
    return barrel;
}

place_coin :: () {
    at := Vector3.{random_float(-22, 22), 1.0, random_float(-22, 22)};
    coin := make_scenery("coin", at, 0.7);
    if coin < 0  return;
    entities[coin].kind   = .COIN;
    entities[coin].shader = find_shader("gold");
}

//
// For the console, which ` opens
//

// Drops coins from the sky, wherever they land
rain :: (count := 10) {
    for 1..clamp(count, 0, 100)  place_coin();
    reply("% more coins\n", clamp(count, 0, 100));
} @Command

// Puts explosive barrels in front of you
barrel :: (count := 1) {
    if caller < 0 { reply("Only a player can do that.\n"); return; }
    player := *players[caller];
    for 0..clamp(count, 1, 20)-1  make_barrel(player.position + direction_of(player.yaw, 0)*3 + Vector3.{0, 0.5 + cast(float)it, 0});
} @Command

// Brings you back to the middle
home :: () {
    if caller < 0 { reply("Only a player can go home.\n"); return; }
    players[caller].position = spawn_place();
    players[caller].velocity = .{};
} @Command @Everyone

// How fast the balls fly
throw_speed := 18.0;  @Command

player_joined :: (who: int) {
    COLORS :: Vector4.[
        .{0.90, 0.35, 0.30, 1}, .{0.30, 0.60, 0.95, 1}, .{0.45, 0.80, 0.40, 1}, .{0.95, 0.75, 0.25, 1},
        .{0.70, 0.45, 0.90, 1}, .{0.30, 0.80, 0.80, 1},
    ];
    player := *players[who];
    player.color    = COLORS[who % COLORS.count];
    player.health   = 100;
    player.position = spawn_place();
    player.held     = -1;
    tell(-1, tprint("% is here", name_of(player)));
}

player_left :: (who: int) {
    let_go(who);
    tell(-1, tprint("% has left", name_of(*players[who])));
}

server_tick :: () {
    for * e: entities {
        if !e.active  continue;
        if e.kind == {
            case .COIN;  coin_tick(e, it_index);
            case .BALL;  ball_tick(e, it_index);
            case .GIB;   gib_tick(e, it_index);
        }
        if e.explosive && fuse_tick(it_index)  continue;
        if e.prop && break_tick(it_index)  continue;
        if e.prop && holder_of(it_index) < 0  prop_tick(e, it_index);
    }
    for * player: players  if player.connected  act(player, it_index);

    if winner >= 0 && ticks >= pause_until {
        winner = -1;
        round += 1;
        for * players  it.score = 0;
    }
}

prop_tick :: (e: *Entity, which: int) {
    before := e.velocity;
    hit := fall(which, .{bounce = 0.1, rub = 8});
    if e.explosive && armed[which] { armed_tick(e, which, before); return; }

    // Whatever stops at once takes damage, and so does what it ran into.
    lost := length(e.velocity - before) - SAFE_SPEED;
    if lost <= 0  return;
    damage(which, lost*FALL_DAMAGE);
    if hit >= 0 && entities[hit].prop  damage(hit, lost*FALL_DAMAGE);
}

// What the buttons do, other than walking
act :: (player: *Player, who: int) {
    input := *inputs[who];
    way := direction_of(player.yaw, player.pitch);
    eye := eye_of(player);

    grabber_tick(player, who);

    if input.buttons & .ATTACK && player.held < 0 && ticks - last_throw[who] > 12 {
        last_throw[who] = ticks;
        ball := make_entity(.SPHERE, eye + way*0.8, .{0.4, 0.4, 0.4}, player.color);
        if ball >= 0 {
            e := *entities[ball];
            e.kind     = .BALL;
            e.model    = find_model("ball");
            e.yaw      = player.yaw;
            e.solid    = false;
            e.owner    = xx who;
            e.velocity = player.velocity + way*throw_speed;
            balls[ball] = .{thrown_at = ticks};
            play_sound_at(find_sound("throw"), eye, 20, 0.6, random_float(0.9, 1.1));
        }
    }
    if input.buttons & .USE && ticks - last_build[who] > 20 {
        last_build[who] = ticks;
        hit, far := look_at(eye, way, 8);
        if hit < 0 && way.y < 0 && eye.y < -way.y*8  hit, far = 0, -eye.y/way.y;    // the ground under everything, if a map has no other
        if hit >= 0 {
            // Next to what is looked at, on a grid
            at := eye + way*(far - 0.05);
            at = .{floor(at.x) + 0.5, floor(at.y) + 0.5, floor(at.z) + 0.5};
            if somebody_at(at, .{1, 1, 1})  return;    // or they would be lifted by it
            crate := make_crate(at);
            if crate >= 0 {
                entities[crate].owner = xx who;
                play_sound_at(find_sound("knock"), at, 25);
            }
        }
    }
}

// Is a player where a box of this size would be?
somebody_at :: (at: Vector3, size: Vector3) -> bool {
    WIDE :: 0.35;
    for * players {
        if !it.connected  continue;
        off := it.position - at;
        if abs(off.x) < size.x*0.5 + WIDE && abs(off.z) < size.z*0.5 + WIDE && off.y < size.y*0.5 && off.y + it.height > -size.y*0.5  return true;
    }
    return false;
}

coin_tick :: (e: *Entity, which: int) {
    e.yaw += 2.5*TICK;
    if winner >= 0  return;
    for * player: players {
        if !player.connected  continue;
        off := player.position + Vector3.{0, 0.9, 0} - e.position;
        if length(off) > 1.1  continue;
        player.score += 1;
        play_sound_at(find_sound("coin"), e.position, 25, 0.7);
        remove_entity(which);
        place_coin();
        if player.score >= COINS_TO_WIN {
            winner      = xx it_index;
            pause_until = ticks + 60*6;
            play_sound(find_sound("win"));
            tell(-1, tprint("% wins round %!", name_of(player), round));
        }
        return;
    }
}

ball_tick :: (e: *Entity, which: int) {
    if ticks - balls[which].thrown_at > 60*6 { remove_entity(which); return; }
    speed := e.velocity;
    hit   := fall(which, .{gravity = 14, bounce = 0.65, rub = 1});
    e.pitch -= length(Vector3.{e.velocity.x, 0, e.velocity.z})*TICK*4;    // it rolls
    if hit < 0  return;
    balls[which].bounces += 1;
    if abs(speed.y) + abs(speed.x) + abs(speed.z) > 2.5 && length(speed - e.velocity) > 1.5 {
        loud := min(length(speed - e.velocity)*0.04, 0.8);
        play_sound_at(find_sound(ifx entities[hit].prop then "knock" else "bounce"), e.position, 25, loud, random_float(0.9, 1.1));
    }
    if entities[hit].explosive && length(speed) > SHOT_SPEED && can_break(hit) { explode(hit); return; }
    if entities[hit].prop {
        entities[hit].velocity += speed*0.25;
        if length(speed) > SHOT_SPEED  damage(hit, length(speed)*BALL_DAMAGE);
    }
}
