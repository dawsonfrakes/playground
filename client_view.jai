//
// What a player sees. This only runs on their own computer.
//

WHITE  :: Vector4.{1, 1, 1, 1};
SOFT   :: Vector4.{1, 1, 1, 0.7};
SHADOW :: Vector4.{0, 0, 0, 0.45};

shown_score: float;    // runs after the real one, for looks

client_frame :: () {
    player := *players[me];
    camera.position = eye_of(player);
    camera.view     = 1.2;
    blasts_frame();

    shown_score = mix(shown_score, cast(float)player.score, min(delta*8, 1));

    if player.held >= 0  carry_far = clamp(carry_far + mouse.wheel*0.4, 2, 6);
    else                 carry_far = CARRY_FAR;

    for * players  if it.connected && it_index != me  draw_player(it, it_index);
}

CARRY_FAR :: 3.0;
carry_far := CARRY_FAR;    // where the grabber holds something, in metres from the eyes

// The keys to walk with. Each player can choose others in Options, under Keys.
CLIENT_KEYS :: string.["MOVE_FORWARD", "W", "MOVE_BACK", "S", "MOVE_LEFT", "A", "MOVE_RIGHT", "D"];

client_input :: (input: *Input) {
    if key_down("MOVE_FORWARD")  input.ahead += 1;
    if key_down("MOVE_BACK")     input.ahead -= 1;
    if key_down("MOVE_RIGHT")    input.right += 1;
    if key_down("MOVE_LEFT")     input.right -= 1;
    input.ahead = clamp(input.ahead, -1, 1);
    input.right = clamp(input.right, -1, 1);
    input.carry = carry_far;
}

//
// The other players. Each is a robot, in the color of that player.
//

looks: [MAX_PLAYERS] Pose;

draw_player :: (player: *Player, who: int) {
    robot := find_model("robot");
    pose  := *looks[who];
    speed := length(Vector3.{player.velocity.x, 0, player.velocity.z});

    // What it does now, and how quickly, so that the feet do not slide
    name  := "idle";
    quick := 1.0;
    if speed > 0.3 { name = "walk"; quick = speed/1.7; }
    if speed > 3.0 { name = "run";  quick = speed/5.5; }
    if !player.on_ground && abs(player.velocity.y) > 1 { name = "jump"; quick = 0.6; }

    // From one into the next within a sixth of a second. `other` is the one before.
    next := find_animation(robot, name);
    if next != pose.animation {
        pose.other      = pose.animation;
        pose.other_time = pose.time;
        pose.animation  = next;
        pose.time       = 0;
        pose.once       = name == "jump";
        pose.blend      = 1;
    }
    pose.time  += delta*quick;
    pose.blend  = max(pose.blend - delta*6, 0);
    draw_model(robot, player.position + Vector3.{0, 0.9, 0}, 1.8, pose.*, yaw = player.yaw, color = mix(WHITE, player.color, 0.6));
}

// Silences somebody for you
mute :: (name: string) { set_voice_of(name, 0); } @Command

// And lets them speak again
unmute :: (name: string) { set_voice_of(name, 1); } @Command

set_voice_of :: (name: string, volume: float) {
    for * players  if it.connected && name_of(it) == name { set_voice_volume(it_index, volume); return; }
    reply("Nobody here is called '%'.\n", name);
}

// Length of the lines in the middle. Everybody has their own
crosshair := 14.0;  @Command

client_draw :: () {
    middle := screen*0.5;

    // Aim. In another color while something is carried
    aim := ifx players[me].held >= 0 then Vector4.{1.0, 0.78, 0.18, 1} else SOFT;
    draw_rectangle(middle.x - 1, middle.y - crosshair*0.5, 2, crosshair, aim);
    draw_rectangle(middle.x - crosshair*0.5, middle.y - 1, crosshair, 2, aim);

    // Score, with a bar that fills up
    x, y := 24.0, screen.y - 78;
    draw_rectangle(x, y, 250, 54, SHADOW);
    draw_text(tprint("% of % coins", players[me].score, COINS_TO_WIN), x + 14, y + 11, 20, WHITE);
    draw_rectangle(x + 14, y + 39, 222, 5, .{1, 1, 1, 0.15});
    draw_rectangle(x + 14, y + 39, 222*clamp(shown_score/COINS_TO_WIN, 0, 1), 5, .{1.0, 0.78, 0.18, 1});

    // Everybody
    line := 0;
    for * players {
        if !it.connected  continue;
        name := name_of(it);
        top  := 24 + cast(float)line*26;
        draw_rectangle(screen.x - 214, top, 190, 24, SHADOW);
        draw_rectangle(screen.x - 214, top, 4, 24, it.color);
        if voices[it_index] > 0.01  draw_rectangle(screen.x - 210, top + 21, 186*voices[it_index], 3, .{0.45, 0.85, 0.55, 1});    // they talk
        draw_text(name, screen.x - 200, top + 5, 15, WHITE);
        score := tprint("%", it.score);
        draw_text(score, screen.x - 34 - text_width(score, 15), top + 5, 15, WHITE);
        line += 1;
    }

    if winner >= 0 {
        text := tprint("% wins round %", name_of(*players[winner]), round);
        wide := text_width(text, 40);
        draw_rectangle(0, middle.y - 130, screen.x, 80, SHADOW);
        draw_text(text, middle.x - wide*0.5, middle.y - 108, 40, .{1.0, 0.85, 0.35, 1});
    }
}
