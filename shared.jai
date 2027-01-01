//
// Playground: collect the coins, throw balls, and build with crates.
//
// This file runs on both sides. Change anything in this folder while the game runs, save it, and it changes
// for everybody at once.
//

DEFAULT_MAP  :: "garden";    // from the folder maps/. It runs on any other as well
MOUNTS       :: string.["dawsonfrakes/props", "dawsonfrakes/explosives"];    // crates and barrels, each a package of its own
COINS_TO_WIN :: 10;

round:        s32;     @Networked
winner:       s32 = -1; @Networked
pause_until:  s64;     @Networked    // tick at which the next round begins

// The player's own computer runs this ahead of the server, so it feels immediate.
player_move :: (player: *Player, input: *Input) {
    how: Walk;
    how.jump    = 6.5;
    how.through = player.held;
    falling := -player.velocity.y;
    was_on_ground := player.on_ground;
    walk(player, input, how);

    // Whoever moves hears this at once, and everybody else from the server.
    if player.on_ground {
        wet := in_water(player.position);
        player.stride += length(Vector3.{player.velocity.x, 0, player.velocity.z})*TICK;
        if !was_on_ground && falling > 3 {
            play_sound_at(find_sound(ifx wet then "slosh" else "land"), player.position, 20, min(falling*0.08, 1));
            player.stride = 0;
        }
        if player.stride > 2.3 {
            player.stride = 0;
            play_sound_at(find_sound(ifx wet then "slosh" else "step"), player.position, 16, 0.45, 0.9 + 0.2*cast(float)(input.yaw*50 - floor(input.yaw*50)));
        }
    }

    if player.position.y < -4  player.position = .{0, 3, 0};
}

// Whether feet that are here are in the water, whatever map it belongs to
in_water :: (feet: Vector3) -> bool {
    i := -1;
    while true {
        i = next_solid(entities, i, feet, feet, any = true);
        if i < 0  return false;
        e := *entities[i];
        if !e.liquid || feet.y >= e.position.y + e.size.y*0.5  continue;
        if e.shape == .BOX || length(Vector3.{feet.x - e.position.x, 0, feet.z - e.position.z}) < e.size.x*0.5  return true;
    }
    return false;
}
