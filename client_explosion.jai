//
// What the player sees and feels. A new blast needs one look down, even if the barrel was in the air.
//

Blast_Seen :: struct {
    when:  s64;
    began: float;
    drop:  float;
}

blasts_seen: [MAX_BLASTS] Blast_Seen;
blast_ready: bool;

blasts_frame :: () {
    shake := 0.0;
    order: [MAX_BLASTS] int;
    away:  [MAX_BLASTS] float;
    count := 0;

    for * blasts {
        if !it.when || it.size <= 0  continue;
        seen := *blasts_seen[it_index];
        if seen.when != it.when {
            seen.when  = it.when;
            seen.began = ifx ticks - it.when > 60 then time - cast(float)(ticks - it.when)/60 else time;
            hit := cast_ray(entities, it.at, .{0, -1, 0}, 12*it.size);
            seen.drop = hit.part*12;
        }

        age := time - seen.began;
        ground := 1 - smoothstep(0.6, 2.2, seen.drop);
        if age >= SOOT_SECONDS || (age >= SMOKE_SECONDS && ground <= 0)  continue;

        look := *blast_looks[it_index];
        look.at  = .{it.at.x, it.at.y, it.at.z, it.size};
        look.age = .{age, cast(float)(it.when % 977) + 37*it_index, seen.drop, ground};

        far := length(it.at - camera.position);
        if age < 1.1 {
            shake += exp(age*-6.2)*max(1 - far/(25*it.size), 0);
            // One lamp per blast leaves room for a whole row going off.
            flash := exp(age*-35);
            flame := exp(age*-4.8)*(1 - smoothstep(0.65, 1.1, age))*(1 + 0.12*sin(43*age));
            energy := Vector3.{1250, 890, 505}*flash + Vector3.{225, 125, 28}*flame;
            draw_light(it.at + Vector3.{0, it.size*(0.36 + age*1.65), 0}, energy*(it.size*it.size), it.size*(10 + flash*6));
        }

        // Far to near, so the next barrel's fire can show through this one's smoke.
        i := count;
        while i > 0 && away[i-1] < far {
            away[i]  = away[i-1];
            order[i] = order[i-1];
            i -= 1;
        }
        order[i] = it_index;
        away[i]  = far;
        count   += 1;
    }
    if !count {
        // Make the pipeline on an empty triangle now. The first flash can be over
        // by the time a driver makes it on demand.
        if !blast_ready && compute_available() {
            upload("blast_looks");
            draw_vertices("blast_corner", .{shader = find_shader("barrel_fire"), count = 3, color = find_picture("explosion_roll"), layer = .GLASS, no_shadow = true});
            blast_ready = true;
        }
        return;
    }

    shake = min(shake, 1.4);
    camera.roll  += sin(time*64)*shake*0.024;
    camera.pitch += sin(time*48)*shake*0.022;

    if !compute_available()  return;
    blast_ready = true;
    upload("blast_looks");
    d := Drawing.{shader = find_shader("barrel_fire"), count = 6, layer = .GLASS, no_shadow = true, color = find_picture("explosion_roll")};
    for 0..count-1 {
        slot := order[it];
        b := blast_looks[slot];
        d.first_thing = xx (slot*BLAST_QUADS);
        d.things = BLAST_QUADS;
        if b.age.x > 2.1  d.things = BLAST_NEAR;
        if b.age.x >= SMOKE_SECONDS  d.things = 1;
        d.position = b.at.xyz;
        d.reach    = 19*b.at.w;
        draw_vertices("blast_corner", d);
    }
}
