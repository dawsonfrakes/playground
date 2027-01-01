//
// Whatever is `explosive` blows up when it is shot, no matter who has put it there: a map, or the gamemode with make_barrel().
// It breaks into pieces, pushes away and breaks what is near, and sets off others.
//

SHOT_SPEED  :: 5.0;     // metres in a second. A ball that only rolls against it does nothing
HIT_SPEED   :: 3.0;     // what something that was thrown has to lose at once to blow up
BLAST_REACH :: 7.0;     // metres, for something as large as a barrel
BLAST_PUSH  :: 15.0;    // metres in a second, right beside it
BLAST_DAMAGE :: 200.0;  // for a crate right beside it, see server_breaking.jai
BARREL_HIGH :: 0.9;

fuses:       [MAX_ENTITIES] s64;    // the tick at which something goes off because another did, or 0
armed:       [MAX_ENTITIES] s32;    // 1 more than the number of who threw it, or 0
blast_count: int;

// Is it time? Then it is gone afterwards.
fuse_tick :: (which: int) -> bool {
    if !fuses[which] || ticks < fuses[which]  return false;
    if !can_break(which) { fuses[which] = 0; return false; }
    explode(which);
    return true;
}

// Something explosive that was thrown blows up as soon as it hits the ground, a wall, a thing or somebody else. Once it lies still
// it is harmless again, until it is shot.
armed_tick :: (e: *Entity, which: int, before: Vector3) {
    if !can_break(which) { armed[which] = 0; return; }
    if length(e.velocity - before) > HIT_SPEED { explode(which); return; }
    for * players {
        if !it.connected || it_index == armed[which] - 1  continue;
        off := e.position - it.position;
        if abs(off.x) < e.size.x*0.5 + 0.4 && abs(off.z) < e.size.z*0.5 + 0.4 && off.y > e.size.y*-0.5 && off.y < it.height + e.size.y*0.5 { explode(which); return; }
    }
    if length(e.velocity) < 0.5  armed[which] = 0;
}

explode :: (which: int) {
    e     := entities[which];
    at    := e.position;
    scale := e.size.y/BARREL_HIGH;
    for * players  if it.connected && it.held == which  let_go(it_index);
    fuses[which] = 0;
    armed[which] = 0;
    remove_entity(which);

    blasts[blast_count % MAX_BLASTS] = .{at = at, size = scale, when = ticks};
    blast_count += 1;
    play_sound_at(find_sound("explosion"), at, 90, 1, random_float(0.92, 1.08));

    reach := BLAST_REACH*scale;
    for * player: players {
        if !player.connected  continue;
        push := push_from(at, player.position + Vector3.{0, player.height*0.5, 0}, reach, -1);
        if length(push) == 0  continue;
        player.velocity += push*0.8;
        player.on_ground = false;
    }
    for * entities {
        if !it.active || it.kind == .COIN  continue;
        loose := it.prop || it.kind == .BALL || it.kind == .GIB;
        if !loose && !it.explosive  continue;
        push := push_from(at, it.position, reach, it_index);
        if length(push) == 0  continue;
        if loose  it.velocity += ifx it.kind == .GIB then push*0.4 else push;
        if it.kind == .GIB  tumble(it_index);
        if it.prop && !it.explosive  damage(it_index, length(push)/BLAST_PUSH*BLAST_DAMAGE);
        if it.explosive && !fuses[it_index]  fuses[it_index] = ticks + random_int(5, 14);    // one after the other sounds better
    }
    make_gibs(*e, max(break_set_of(*e), 0), 5, 9);    // those of the barrel for whatever has none of its own
}

// How fast something flies away from an explosion, up more than it should. Nothing if it is too far, or behind a wall.
push_from :: (at: Vector3, there: Vector3, reach: float, which: int) -> Vector3 {
    off := there - at;
    far := length(off);
    if far >= reach  return .{};
    way := ifx far > 0.01 then off/far else Vector3.{0, 1, 0};
    hit := cast_ray(entities, at, way, far);
    if hit.entity >= 0 && hit.entity != which && !entities[hit.entity].prop  return .{};
    strong := 1 - far/reach;
    return (way + Vector3.{0, 0.5, 0})*(BLAST_PUSH*strong);
}
