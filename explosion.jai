//
// Explosions, as far as both sides know about them. What one does is in server_explosion.jai, and what it looks like in
// client_explosion.jai and shader_explosion.jai.
//

Blast :: struct {
    at:   Vector3;
    size: float;      // 1 for a barrel
    when: s64;        // the tick
}

blasts: [MAX_BLASTS] Blast;  @Networked    // the last ones
