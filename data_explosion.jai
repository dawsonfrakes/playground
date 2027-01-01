//
// Each barrel keeps one slot, even when only its mark is left.
//

MAX_BLASTS :: 16;
SOOT_SECONDS :: 18.0;
SMOKE_SECONDS :: 5.6;

Blast_Look :: struct {
    at:  Vector4;     // centre and scale
    age: Vector4;     // seconds, seed, drop to the ground in barrel units, ground strength
}

blast_looks: [MAX_BLASTS] Blast_Look;  @Buffer

// Draw the mark first. The dirt, fire and hot metal stop at different times.
BLAST_DUST   :: 2;
BLAST_JETS   :: BLAST_DUST + 44;
BLAST_BODY   :: BLAST_JETS + 14*10;
BLAST_NEAR   :: BLAST_BODY + 22;
BLAST_SPARKS :: BLAST_NEAR + 36;
BLAST_ASH    :: BLAST_SPARKS + 320;
BLAST_FLASH  :: BLAST_ASH + 160;
BLAST_QUADS  :: BLAST_FLASH + 1;
