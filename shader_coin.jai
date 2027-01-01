// The coins
gold :: (s: Surface) -> Vector4 {
    t := textured(s);
    t.glow = t.color.xyz*(0.16 + 0.08*sin(frame.time*4 + s.position.x));    // so that one sees them from afar
    return lit(t, t.color);
} @Shader
