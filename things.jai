//
// Things in the world: making them, finding them, and letting them fall. This is a part of the gamemode like any other,
// so change what you like.
//

// The number of a fresh entity, or -1 if all are taken.
make_entity :: (shape: Shape, position: Vector3, size: Vector3, color: Vector4) -> int {
    for * entities {
        if it.active  continue;
        it.* = .{active = true, shape = shape, solid = true, position = position, size = size, color = color};
        return it_index;
    }
    return -1;
}

remove_entity :: (which: int) {
    entities[which] = .{};
    forget(which);
}

// A small ball that shines. `color` is how much light there is one metre away, and the sun is about 4. With `wide` it has a cone of so
// many radians, that points where `yaw` and `pitch` of the entity say. See lamp in Base_Entity.
make_lamp :: (position: Vector3, color: Vector3, reach := 10.0, wide := 0.0) -> int {
    most  := max(color.x, max(color.y, max(color.z, 0.001)));
    which := make_entity(.SPHERE, position, .{0.2, 0.2, 0.2}, .{color.x/most, color.y/most, color.z/most, 1});
    if which < 0  return which;
    e := *entities[which];
    e.solid = false;
    e.glow  = 3;
    e.lamp, e.lamp_reach, e.lamp_wide = color, reach, wide;
    return which;
}

// What lies in the way from a point, up to a distance. The number of the entity or -1, and how far it is.
look_at :: (from: Vector3, way: Vector3, most: float) -> int, float {
    hit := cast_ray(entities, from, way, most, any = true);
    return hit.entity, hit.part*most;
}

//
// Falling, bouncing and resting: a box that is never turned, against everything solid. This is for things that only fly
// and land, like a grenade or a coin. What tumbles, rolls or hangs on a rope is for move_bodies(), see api/bodies.jai.
//

Fall :: struct {
    gravity      := 15.0;
    bounce       := 0.4;       // how much of the speed comes back
    rub          := 4.0;       // how quickly it stops sliding on something
    floor_height := 0.0;       // the ground under everything
}

// Moves an entity by its velocity for one tick. For server_tick. Gives the entity that it ran into, or -1.
fall :: (which: int, how: Fall) -> int {
    e := *entities[which];
    e.velocity.y -= how.gravity*TICK;
    left := e.velocity*TICK;
    into := -1;

    // Along whatever it hits, up to three times
    for 1..3 {
        hit := sweep_box(entities, e.position, e.size, left, which);
        if hit.deep > 0  e.position += hit.normal*hit.deep;
        else             e.position += left*hit.part;
        if hit.entity < 0  break;
        into = hit.entity;
        left = left*(1 - hit.part);
        left -= hit.normal*dot(left, hit.normal);
        bump(e, hit.normal, how);
    }
    low := how.floor_height + e.size.y*0.5;
    if e.position.y < low {
        e.position.y = low;
        bump(e, .{0, 1, 0}, how);
    }
    return into;
}

// What is left of a velocity after running into something. Slow things do not bounce, or they would never rest.
bump :: (e: *Entity, normal: Vector3, how: Fall) {
    speed := -dot(e.velocity, normal);
    if speed <= 0  return;
    back := ifx speed > 1 then how.bounce else 0.0;
    e.velocity += normal*(speed*(1 + back));
    if normal.y > 0.5 {
        slower := 1 - min(how.rub*TICK, 1);
        e.velocity.x *= slower;
        e.velocity.z *= slower;
    }
}
