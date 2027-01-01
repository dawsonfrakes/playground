//
// How players walk and look around. This is a part of the gamemode like any other, so change what you like.
//

direction_of :: (yaw: float, pitch: float) -> Vector3 {
    return .{-sin(yaw)*cos(pitch), sin(pitch), -cos(yaw)*cos(pitch)};
}

eye_of :: (player: *Player) -> Vector3 {
    return player.position + Vector3.{0, player.height - 0.15, 0};
}

name_of :: (player: *Player) -> string {
    s: string;
    s.data = player.name.data;
    while s.count < player.name.count && player.name[s.count]  s.count += 1;
    return s;
}

//
// Walking
//

Walk :: struct {
    speed        := 5.0;       // metres in a second
    run          := 8.0;
    jump         := 5.5;       // how fast up
    gravity      := 15.0;
    grip         := 12.0;      // how quickly the feet take hold
    air_grip     := 2.0;
    wide         := 0.35;      // half of a body
    step         := 0.35;      // the highest thing to walk up on
    steep        := 0.7;       // how far up the ground has to point, from 0 to 1, to stand on it. 0.7 is a slope of 45 degrees
    floor_height := 0.0;       // the ground under everything
    through      := -1;        // the number of an entity that is not in the way, such as what the player carries
}

// Moves a player as in most games that are seen through somebody's eyes. For player_move.
walk :: (player: *Player, input: *Input, how: Walk) {
    player.yaw   = input.yaw;
    player.pitch = input.pitch;

    // Where the keys point, seen from the eyes
    ahead := Vector3.{-sin(input.yaw), 0, -cos(input.yaw)};
    right := Vector3.{cos(input.yaw), 0, -sin(input.yaw)};
    want  := ahead*input.ahead + right*input.right;
    if length(want) > 1  want = normalize(want);
    want = want*(ifx input.buttons & .RUN then how.run else how.speed);

    grip := (ifx player.on_ground then how.grip else how.air_grip)*TICK;
    if grip > 1  grip = 1;
    player.velocity.x += (want.x - player.velocity.x)*grip;
    player.velocity.z += (want.z - player.velocity.z)*grip;
    player.velocity.y -= how.gravity*TICK;
    was_on_ground := player.on_ground;
    if was_on_ground && input.buttons & .JUMP  player.velocity.y = how.jump;

    player.on_ground = false;
    get_out(player, how);

    // Along the ground, and if something is in the way, perhaps on top of it. What does not help is not done.
    was  := player.position;
    move := Vector3.{player.velocity.x*TICK, 0, player.velocity.z*TICK};
    wall := slide(player, how, move);
    if was_on_ground && player.velocity.y <= 0 && length(was + move - player.position) > 0.005 {
        low := player.position;
        player.position = was;
        if !step_up(player, how, move, length(low - was))  player.position = low;
    }
    gone := player.position - was;
    if wall && abs(gone.x) < abs(move.x) - 0.005  player.velocity.x = 0;
    if wall && abs(gone.z) < abs(move.z) - 0.005  player.velocity.z = 0;

    // Down, or up in a jump. Whoever walks down some steps stays on them, instead of falling from one to the next.
    falls := player.velocity.y <= 0;
    hit   := go(player, how, .{0, player.velocity.y*TICK, 0});
    if falls && hit.entity < 0 && was_on_ground && player.position.y > how.floor_height {
        air := player.position;
        hit  = go(player, how, .{0, -how.step, 0});
        if (hit.entity < 0 || hit.normal.y < how.steep) && player.position.y > how.floor_height  player.position = air;    // there is nothing so near
    }
    if falls && hit.entity >= 0 && hit.normal.y < how.steep {
        // Too steep to stand on, so down along it
        left := Vector3.{0, player.velocity.y*TICK*(1 - hit.part), 0};
        player.velocity -= hit.normal*min(dot(player.velocity, hit.normal), 0);
        go(player, how, left - hit.normal*dot(left, hit.normal));
    } else if hit.entity >= 0 {
        player.velocity.y = 0;
        player.on_ground  = falls;
    }

    if player.position.y <= how.floor_height {
        player.position.y = how.floor_height;
        if player.velocity.y < 0  player.velocity.y = 0;
        player.on_ground = true;
    }
}

HAIR :: 0.001;    // stays free between a body and what it touches, so that the next move is not stopped by it

// What is in the way of a body that goes so far
in_way :: (player: *Player, how: Walk, way: Vector3) -> Hit {
    size := Vector3.{how.wide*2, player.height, how.wide*2};
    return sweep_box(entities, player.position + Vector3.{0, size.y*0.5, 0}, size, way, how.through);
}

// Goes there, or as far as it is free
go :: (player: *Player, how: Walk, way: Vector3) -> Hit {
    hit := in_way(player, how, way);
    if hit.deep > 0  return hit;
    player.position += way*hit.part;
    if hit.entity >= 0  player.position += hit.normal*HAIR;
    return hit;
}

// The same, and then on along whatever is in the way. True if that was a wall, and not only a slope to walk up.
slide :: (player: *Player, how: Walk, way: Vector3) -> bool {
    left := way;
    wall := false;
    for 1..3 {
        hit := go(player, how, left);
        if hit.entity < 0  return wall;
        normal := hit.normal;
        if normal.y < how.steep {
            wall = true;
            if normal.y > 0  normal = normalize(Vector3.{normal.x, 0, normal.z});    // nobody gets up on it
        }
        left  = left*(1 - hit.part);
        left -= normal*dot(left, normal);
    }
    return wall;
}

// Lifts a foot, goes on, and puts it down again. Only if there is room above, if that leads further than without it, and if there
// is something to stand on. So nobody gets higher than `step` at once, and never on top of a wall.
step_up :: (player: *Player, how: Walk, way: Vector3, without: float) -> bool {
    from := player.position;
    go(player, how, .{0, how.step, 0});
    lifted := player.position.y - from.y;
    if lifted < HAIR  return false;
    slide(player, how, way);
    gone := player.position - from;
    gone.y = 0;
    if length(gone) < without + 0.002  return false;
    return go(player, how, .{0, -lifted, 0}).normal.y >= how.steep;
}

// Something has come to where the body is, such as a lift or a crate. Out of it by the shortest way, which is hardly ever the one up.
get_out :: (player: *Player, how: Walk) {
    for 1..4 {
        hit := in_way(player, how, .{0, -HAIR*0.5, 0});
        if hit.deep <= 0  return;
        player.position += hit.normal*(hit.deep + HAIR);
    }
}
