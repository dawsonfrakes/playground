//
// Crates and barrels take damage from balls, from being thrown or falling, and from explosions. After enough of it they break
// into pieces. BREAK_SETS says what breaks, how much it stands, and into what. Add a line for a model of your own.
//
// To keep something whole, set `unbreakable` of an entity, which a map can do as well:
//
//     place(entities, .{..., model = find_model("crate"), prop = true, unbreakable = true});
//
// or props_break = false for all of them, in a script at any time or in the console. Then nothing blows up either.
//

props_break := true;  @Command

SAFE_SPEED  :: 6.0;    // metres in a second that something can lose at once without harm
FALL_DAMAGE :: 6.0;    // for each one above that
BALL_DAMAGE :: 1.6;    // for each metre in a second that the ball has. A fresh one has 18

Break_Set :: struct {
    model:  string;
    pieces: string;    // pieces_1, pieces_2 and so on
    sound:  string;    // when it breaks
    lands:  string;    // and when a piece lands
    high:   float;     // of the whole thing, as it was made
    stands: float;     // how much damage it takes
    first:  int;       // in GIB_SHAPES
    count:  int;
}

BREAK_SETS :: Break_Set.[
    .{"barrel_explosive", "barrel_gib",      "",             "clank", 0.9,   1,  0, 6},
    .{"barrel",           "barrel_gib_blue", "barrel_break", "clank", 0.9, 150,  6, 6},
    .{"crate",            "crate_gib",       "crate_break",  "clack", 1.0,  90, 12, 8},
];

breaks_at: [MAX_ENTITIES] s64;    // the tick after the one that was too much, or 0

can_break :: (which: int) -> bool { return props_break && !entities[which].unbreakable; }

// What something breaks into: its place in BREAK_SETS, or -1
break_set_of :: (e: *Entity) -> int {
    if !e.model  return -1;
    for BREAK_SETS  if find_model(it.model) == e.model  return it_index;
    return -1;
}

// How much it has taken is kept with it, until it is removed.
damage :: (which: int, much: float) {
    if !can_break(which) || entities[which].explosive  return;
    set_number := break_set_of(*entities[which]);
    if set_number < 0  return;
    hurt := get_float(which, "hurt") + much;
    set(which, "hurt", hurt);
    if hurt >= BREAK_SETS[set_number].stands  breaks_at[which] = ticks + 1;    // not in the middle of an explosion
}

// Does it break now? Then it is gone afterwards.
break_tick :: (which: int) -> bool {
    if !breaks_at[which] || ticks < breaks_at[which]  return false;
    breaks_at[which] = 0;
    if !can_break(which)  return false;
    break_prop(which);
    return true;
}

break_prop :: (which: int) {
    e := entities[which];
    set_number := break_set_of(*e);
    if set_number < 0  return;
    for * players  if it.connected && it.held == which  let_go(it_index);
    breaks_at[which] = 0;
    remove_entity(which);
    play_sound_at(find_sound(BREAK_SETS[set_number].sound), e.position, 40, 0.9, random_float(0.92, 1.08));
    make_gibs(*e, set_number, 1.5, 4);
}

//
// The pieces
//

GIB_SECONDS :: 14.0;

Gib_Shape :: struct {
    middle: Vector3;    // from the middle of the whole thing, which has a yaw of 0
    high:   float;      // as it was made
    face:   Vector3;    // which way its flat side looks
    thick:  float;      // how high it is when that is up
}

Gib :: struct {
    until: s64;
    thick: float;
    high:  float;
    spin:  Vector2;     // pitch and roll, in radians a second
    flat:  Vector2;     // pitch and roll, when it lies on the ground
    loose: bool;        // it still turns
    lands: s32;         // a sound
}

gibs: [MAX_ENTITIES] Gib;

make_gibs :: (from: *Entity, set_number: int, slow: float, quick: float) {
    s     := BREAK_SETS[set_number];
    scale := from.size.y/s.high;
    lands := find_sound(s.lands);
    right := Vector3.{cos(from.yaw), 0, -sin(from.yaw)};
    back  := Vector3.{sin(from.yaw), 0,  cos(from.yaw)};
    for 0..s.count-1 {
        shape := GIB_SHAPES[s.first + it];
        m     := shape.middle*scale;
        out   := right*m.x + back*m.z;
        which := make_model(tprint("%_%", s.pieces, it + 1), from.position + out + Vector3.{0, m.y, 0}, .{0, shape.high*scale, 0});
        if which < 0  return;
        e := *entities[which];
        e.kind  = .GIB;
        e.solid = false;
        e.yaw   = from.yaw;
        e.color = from.color;
        way := Vector3.{random_float(-0.5, 0.5), random_float(0.5, 1.2) + m.y, random_float(-0.5, 0.5)};
        if length(out) > 0.05*scale  way += normalize(out);
        e.velocity = from.velocity*0.5 + way*random_float(slow, quick);

        // It comes to lie on its flat side.
        f   := shape.face;
        gib := *gibs[which];
        gib.* = .{until = ticks + cast(s64)(GIB_SECONDS*60) + random_int(0, 90), thick = shape.thick*scale, high = shape.high*scale, lands = lands};
        gib.flat = .{atan2(-f.z, sqrt(f.x*f.x + f.y*f.y)), atan2(f.x, f.y)};
        tumble(which);
    }
}

tumble :: (which: int) {
    gibs[which].spin  = .{random_float(-11, 11), random_float(-11, 11)};
    gibs[which].loose = true;
}

gib_tick :: (e: *Entity, which: int) {
    gib  := *gibs[which];
    left := gib.until - ticks;
    if left <= 0 { remove_entity(which); return; }

    // It falls as if it were a flat box, whichever way it is turned
    before := e.velocity;
    e.size  = .{0.2, gib.thick, 0.2};
    fall(which, .{bounce = 0.35, rub = 5});
    e.size  = .{0, gib.high*min(cast(float)left/30, 1), 0};    // and goes away at last
    touched := e.velocity.y > before.y + 0.01;
    if touched && before.y < -3  play_sound_at(gib.lands, e.position, 25, min(before.y*-0.06, 0.6), random_float(0.8, 1.3));

    if touched  gib.spin = gib.spin*0.8;
    if touched && before.y > -2  gib.loose = false;
    if gib.loose {
        e.pitch += gib.spin.x*TICK;
        e.roll  += gib.spin.y*TICK;
    } else {
        e.pitch = turn_towards(e.pitch, gib.flat.x, 0.2);
        e.roll  = turn_towards(e.roll,  gib.flat.y, 0.2);
    }
}

// A part of the way to an angle, the shorter way around
turn_towards :: (angle: float, goal: float, part: float) -> float {
    off := goal - angle;
    off -= floor(off/TAU + 0.5)*TAU;
    return angle + off*part;
}

// In the order of BREAK_SETS, and of the numbers of their files
GIB_SHAPES :: Gib_Shape.[
    .{.{0.002, 0.491, -0.009}, 0.257, .{0.314, 0.900, -0.303}, 0.144},
    .{.{-0.007, -0.347, -0.004}, 0.206, .{0.000, 1.000, 0.000}, 0.206},
    .{.{0.063, 0.013, -0.246}, 0.816, .{0.093, -0.006, -0.996}, 0.160},
    .{.{-0.193, 0.023, 0.031}, 0.784, .{-0.956, -0.052, 0.288}, 0.257},
    .{.{0.110, 0.017, 0.076}, 0.807, .{0.838, -0.001, 0.546}, 0.260},
    .{.{-0.248, 0.409, -0.188}, 0.170, .{-0.820, -0.023, -0.573}, 0.063},

    .{.{0.002, 0.491, -0.009}, 0.257, .{0.314, 0.900, -0.303}, 0.144},
    .{.{-0.007, -0.347, -0.004}, 0.206, .{0.000, 1.000, 0.000}, 0.206},
    .{.{0.063, 0.013, -0.246}, 0.816, .{0.093, -0.006, -0.996}, 0.160},
    .{.{-0.193, 0.023, 0.031}, 0.784, .{-0.956, -0.052, 0.288}, 0.257},
    .{.{0.110, 0.017, 0.076}, 0.807, .{0.838, -0.001, 0.546}, 0.260},
    .{.{-0.248, 0.409, -0.188}, 0.170, .{-0.820, -0.023, -0.573}, 0.063},

    .{.{0.002, 0.441, -0.009}, 0.257, .{0.314, 0.900, -0.303}, 0.144},
    .{.{-0.007, -0.397, -0.004}, 0.206, .{0.000, 1.000, 0.000}, 0.206},
    .{.{0.063, -0.037, -0.246}, 0.816, .{0.093, -0.006, -0.996}, 0.160},
    .{.{-0.193, -0.027, 0.031}, 0.784, .{-0.956, -0.052, 0.288}, 0.257},
    .{.{0.110, -0.033, 0.076}, 0.807, .{0.838, -0.001, 0.546}, 0.260},
    .{.{-0.248, 0.359, -0.188}, 0.170, .{-0.820, -0.023, -0.573}, 0.063},
    .{.{0.002, 0.441, -0.009}, 0.257, .{0.314, 0.900, -0.303}, 0.144},
    .{.{-0.248, 0.359, -0.188}, 0.170, .{-0.820, -0.023, -0.573}, 0.063},
];
