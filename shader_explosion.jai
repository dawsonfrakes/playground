//
// A roll of burning gas, seen from the side. The bake keeps the heat and the light separate
// so one pocket can still be on fire when another has turned black.
//

Blast_Vertex :: struct {
    screen: Vector4;
    spot:   Vector2;
    kind:   float;
    high:   float;
    fire:   Vector4;    // heat, opacity, light and age
    film:   Vector4;    // corners of the two frames
    blend:  float;
    mist:   Vector4;
}

blast_corner :: (vertex: int, thing: int) -> Blast_Vertex {
    p: Blast_Vertex;
    b := blast_looks[thing/BLAST_QUADS];
    i := thing % BLAST_QUADS;
    t := b.age.x;
    scale := b.at.w;
    if scale <= 0  return p;
    drop := b.age.z;
    ground := b.age.w;
    seed := b.age.y*613 + cast(float)i;
    a := chance(.{seed, 1});
    h := chance(.{seed, 2});
    j := chance(.{seed, 3});
    angle := a*TAU;
    way := Vector3.{cos(angle), 0, sin(angle)};
    c := shape_corner(vertex)*2 - Vector2.{1, 1};
    eye := (frame.eye - b.at.xyz)/scale;
    view := normalize(eye);
    side := normalize(cross(Vector3.{0, 1, 0}, view) + Vector3.{0.0001, 0, 0});
    up := cross(view, side);
    centre: Vector3;
    w, tall, roll, film: float;
    p.fire = .{0, 1, 1, t};

    if i == 0 {
        if ground <= 0  return p;
        p.kind = 1;
        centre.y = -drop + 0.009;
        side = way;
        up = .{way.z, 0, -way.x};
        w = 2.45*min(1, 0.18 + 15*t);
        tall = w;
        p.fire.y = ground*(1 - smoothstep(12, SOOT_SECONDS, t));
    } else if i == 1 {
        if t >= 0.32  return p;
        // A thin fringe of condensation at the pressure front.
        p.kind = 2;
        w = 0.43 + 31*t;
        tall = w;
        p.fire.y = (1 - smoothstep(0.05, 0.32, t))*0.082;
    } else if i < BLAST_JETS || (i >= BLAST_NEAR && i < BLAST_SPARKS) {
        if ground <= 0 || t > 2.1  return p;
        p.kind = 3;
        rim := i < BLAST_JETS;
        life := ifx rim then 0.48 + 0.53*j else 1.02 + 1.06*j;
        if t >= life  return p;
        angle = (cast(float)i + 0.72*a)*TAU/(ifx rim then 44.0 else 36.0) + b.age.y;
        way = .{cos(angle), 0, sin(angle)};
        out := 1 - exp(-5.4*t);
        reach := ifx rim then 4.8 + h else 1.2 + h*3.0;
        centre = way*(0.23 + reach*out);
        centre.y = -drop + 0.08 + (0.16 + a*0.32)*t;
        w = 0.22 + out*(0.84 + 0.64*a);
        tall = (0.14 + out*(0.29 + 0.62*j))*(ifx rim then 0.74 else 1.15);
        roll = (h - 0.5)*0.4;
        film = 15 + h*16 + 29*t/life;
        p.fire.y = ground*(1 - smoothstep(0.1, 1, t/life))*(0.12 + 0.29*a);
        p.fire.z = 0.5 + 0.5*h;
    } else if i < BLAST_BODY {
        // Narrow, torn wakes along the paths of the heavier burning pieces.
        if t > 1.55  return p;
        k := i - BLAST_JETS;
        id := cast(float)(k/10) + b.age.y*20;
        along := cast(float)(k % 10)*0.1;
        speed := chance(.{id, 31});
        lift := chance(.{id, 32});
        angle = chance(.{id, 33})*TAU;
        path := normalize(Vector3.{cos(angle), 0.19 + lift*1.45, sin(angle)});
        spent := t + along*0.47;
        if spent >= 1.55  return p;
        tip := (1 - exp(-4*t))*(2.62 + 3.1*speed);
        centre = path*(tip*(1 - along));
        centre.y += (t*along - t*t*(1 - along)*2.6);
        if centre.y < -drop  return p;
        w = (0.033 + along*0.22 + t*(0.09 + a*0.41))*min(1, 14*t);
        up = normalize(path - Vector3.{0, t*0.24, 0});
        side = normalize(cross(up, view) + Vector3.{0.0001, 0, 0});
        tall = w + tip*0.10;
        centre += side*((a - 0.5)*w*0.99);
        film = min(62, h*21 + 32*t);
        p.fire.x = -0.16 - spent*1.66 + 0.42*(speed - 0.5);
        p.fire.y = (0.36 + h*0.36)*(1 - smoothstep(0.12, 0.68 + 0.43*j, spent))*smoothstep(1.1, 3.1, length(eye - centre));
        p.fire.z = 0.85;
        if k % 10 == 0 {
            p.fire.x += 0.63*(1 - smoothstep(0, 0.46, t));
            tall *= 0.53;
        }
    } else if i < BLAST_NEAR {
        k := i - BLAST_BODY;
        // The crown, the skirts and the hot centre all rise at different rates.
        crown := k < 8;
        core  := k >= 16 && k < 19;
        life := ifx crown then 4.2 + 1.4*h else 2.2 + 2.2*h;
        if t >= life  return p;
        out := 1 - exp(-t*(9 + 6*j));
        drift := Vector3.{0.52, 0, -0.16}*(t*t/(1 + t));
        angle = cast(float)k*2.4 + b.age.y + a*0.95;
        way = .{cos(angle), 0, sin(angle)};
        centre = way*(out*(0.65 + a*1.39));
        centre.y = out*(ifx crown then 0.81 + 1.04*h else h*0.78 - 0.3);
        centre.y += t*(ifx crown then 0.75 + 0.44*j else 0.38 + 0.56*j);
        w = 0.22 + out*(0.76 + 0.74*j) + t*0.30;
        tall = w*(0.85 + 0.46*h);
        p.fire.x = 0.105 + (j - 0.5)*0.49 - 1.82*t;
        if core {
            centre = way*(out*0.58);
            centre.y = out*(0.18 + h*0.75) + t*(0.52 + 0.65*h);
            w = 0.49 + out*1.57 + t*0.14;
            tall = w;
            p.fire.x = 0.45 - t*(1.23 + a*0.41);
        }
        centre += drift;
        roll = (a - 0.5)*1.62 + (h - 0.5)*t;
        film = min(62, a*9 + j*5 + 26*(1 - exp(-1.45*t)) + 5*t);
        p.fire.y = 1 - smoothstep(0.16, 1, t/life);
        p.fire.z = 0.62 + 0.4*smoothstep(-0.2, 2, centre.y);
        if k >= 19  p.fire.y *= 0.73;
        p.fire.y *= smoothstep(0.07, 0.36, length(eye - centre));
    } else if i < BLAST_ASH {
        if t > 2.1  return p;
        p.kind = 4;
        chunk := i - BLAST_SPARKS < 48;
        life := ifx chunk then 1.1 + h else 0.22 + h*0.96;
        if t >= life  return p;
        lift := chance(.{seed, 5})*1.39 - 0.4;
        path := way*sqrt(max(1 - lift*lift, 0));
        path.y = lift;
        speed := ifx chunk then 6 + 14*j else 12 + 33*j;
        drag := ifx chunk then 1.55 else 3.85;
        slow := exp(-drag*t);
        centre = path*(speed*(1 - slow)/drag);
        centre.y -= 4.9*t*t;
        velocity := path*(speed*slow);
        velocity.y -= 9.8*t;
        // Fold the first arc at the floor. The next impact takes the spark out.
        if centre.y < -drop {
            depth := -drop - centre.y;
            if depth > 2.6 || !chunk  return p;
            centre.y = -drop + depth*(2.6 - depth)*0.23;
            velocity.y *= (depth*2 - 2.6)*0.23;
        }
        up = normalize(velocity);
        side = normalize(cross(up, normalize(eye - centre)) + Vector3.{0.0001, 0, 0});
        w = (ifx chunk then 0.011 + a*0.016 else 0.004 + h*0.007);
        w = max(w, length(centre - eye)*0.8/frame.size.y);
        tall = w*1.6 + length(velocity)*(ifx chunk then 0.004 else 0.006)*min(1, t*60);
        p.fire.x = 1 - t/life;
        p.fire.y = min(1, p.fire.x*5)*smoothstep(0.28, 1.7, length(eye - centre));
        // Let the cloud hide sparks on its far side.
        p.fire.y *= mix(0.12, 1, smoothstep(-0.2, 1.7, dot(centre, view)));
        p.fire.y = mix(p.fire.y, min(1, p.fire.x*5), smoothstep(2.4, 3.55, length(centre - view*dot(centre, view))));
        p.fire.z = ifx chunk then 1.0 else 0.0;
    } else if i < BLAST_FLASH {
        // Flakes of burning fuel go up with the smoke, curling back in the eddies.
        if t > 2.1  return p;
        life := 0.59 + 1.50*j;
        if t >= life  return p;
        p.kind = 4;
        drift := 1 - exp(-t*6);
        swing := 3.7*t + angle*3;
        centre = way*((0.52 + 2.66*h)*drift);
        centre.x += 0.29*t + 0.18*drift*sin(swing);
        centre.y = drift*(0.21 + 2.61*chance(.{seed, 17})) + t*(0.43 + h*1.51) - 0.78*t*t;
        if centre.y < -drop  return p;
        w = max(0.005 + 0.013*a*j, length(eye - centre)*0.74/frame.size.y);
        tall = w*(1.18 + h*1.96);
        roll = swing;
        p.fire.x = 0.5 + 0.25*cos(swing*3 + t*9);
        p.fire.y = smoothstep(0.12, 0.46, t)*(1 - smoothstep(0.52, 1, t/life));
        p.fire.y *= smoothstep(-0.44, 1.22, dot(centre, view))*smoothstep(0.5, 2, length(eye - centre));
        p.fire.z = 0.46;
    } else {
        if t > 0.18  return p;
        p.kind = 5;
        w = 4.6;
        tall = w;
        centre += view*min(1.2, length(eye)*0.45);
        p.fire.y = exp(-t*53);
    }

    local := centre + side*(c.x*w*cos(roll) - c.y*tall*sin(roll)) + up*(c.y*tall*cos(roll) + c.x*w*sin(roll));
    p.screen = to_screen(b.at.xyz + local*scale);
    p.spot = c;
    p.high = local.y + drop;
    if p.kind == 0 || p.kind == 3 {
        f := floor(film);
        row := floor(f/8);
        next := floor((f + 1)/8);
        p.film = Vector4.{f - row*8, row, f + 1 - next*8, next}*0.125;
        p.blend = fract(film);
        if h < 0.5  p.spot.x = -p.spot.x;
        p.mist.xyz = haze_color(-view);
        p.mist.w = 1 - exp(-length(eye - centre)*scale*frame.sky.fog);
    }
    return p;
} @Vertices

barrel_fire :: (p: Blast_Vertex) -> Vector4 {
    r := length(p.spot);
    if r > 1  discard();
    t := p.fire.w;
    alpha := p.fire.y;
    if p.kind == 1 {
        grit := noise(p.spot*37)*0.33 + noise(p.spot*8)*0.47 + noise(p.spot*110)*0.20;
        spokes := noise(p.spot*(32/max(0.01, r)));
        edge := r + (grit - 0.5)*0.56 + (spokes - 0.5)*r*0.42;
        mark := (1 - smoothstep(0.16, 0.84, edge))*(1 - smoothstep(0.8, 1, r));
        return .{0.065 + grit*0.09, 0.052 + grit*0.06, 0.046 + grit*0.052, mark*alpha*0.91*smoothstep(0.08, 0.43, t)};
    }
    if p.kind == 2 {
        rim := smoothstep(0.81, 0.978, r)*(1 - smoothstep(0.978, 1, r));
        return .{1.18, 1.12, 1.02, rim*alpha*smoothstep(0, 0.6, p.high)};
    }
    if p.kind == 4 {
        u := p.fire.x;
        hot := smoothstep(0, 0.55, u);
        ray := 1 - abs(p.spot.x);
        heat := (0.5 + 0.5*p.spot.y)*ray;
        burn := Vector3.{2.8, 1.72 + 1.08*heat*u, 0.09 + 1.06*heat*u};
        c := mix(Vector3.{0.11, 0.055, 0.02}, burn, hot*(1 - p.fire.z*0.44));
        return .{c.x, c.y, c.z, alpha*ray*(1 - r*r)};
    }
    if p.kind == 5 {
        fall := 1 - r;
        return .{12, 11.7, 9.3, fall*fall*alpha*smoothstep(0, 0.48, p.high)};
    }
    uv := Vector2.{1 + p.spot.x, 1 - p.spot.y}*0.0625;
    gas := mix(sample_color(p.film.xy + uv), sample_color(Vector2.{p.film.z, p.film.w} + uv), p.blend);
    if gas.w < 0.008  discard();
    alpha *= gas.w*smoothstep(0, 0.24, p.high);
    gas.xyz = gas.xyz/max(gas.w, 0.07);
    out: Vector4;
    if p.kind == 3 {
        out.xyz = Vector3.{0.56, 0.48, 0.38}*(0.65 + gas.y*0.66 + p.fire.z*0.25);
        out.xyz += Vector3.{1.16, 0.81, 0.29}*exp(-t*6);
    } else {
        shade := (0.036 + 0.41*gas.y*gas.y)*p.fire.z;
        smoke := Vector3.{shade, shade, shade*1.055}*frame.sky.light;
        heat := clamp(gas.x + p.fire.x - r*r*0.14, 0, 1);
        smoke += Vector3.{0.69, 0.33, 0.063}*(gas.z*gas.z*exp(-t*3));
        // Too much red at the bright end washes the whole flame pink after tonemapping.
        coal := mix(smoke, Vector3.{0.55, 0.275, 0.059}, smoothstep(0.035, 0.23, heat));
        amber := mix(coal, Vector3.{1.20, 0.70, 0.069}, smoothstep(0.2, 0.45, heat));
        gold := mix(amber, Vector3.{1.68, 1.44, 0.22}, smoothstep(0.39, 0.67, heat));
        out.xyz = mix(gold, Vector3.{3.3, 3.09, 1.83}, smoothstep(0.62, 0.95, heat));
    }
    out.xyz = mix(out.xyz, p.mist.xyz, p.mist.w);
    out.w = alpha;
    return out;
} @Shader
