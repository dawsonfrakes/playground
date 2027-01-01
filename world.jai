//
// What there is in this gamemode. The engine finds these variables by their names, and in them the members of
// Base_Player, Base_Entity and Base_Input. Everything else is only for the scripts here.
//

Player :: struct {
    #as using base: Base_Player;
    on_ground: bool;
    velocity:  Vector3;
    health:    s32;
    score:     s32;
    stride:    float;          // metres since the last step that one could hear
    color:     Vector4 = .{1, 1, 1, 1};
    held:      s32 = -1;       // the entity that they carry, see server_grabber.jai
}

Kind :: enum s32 {
    SCENERY;                   // and all that the map has put there
    COIN;
    BALL;
    GIB;                       // a piece of something that blew up, see server_explosion.jai
}

Entity :: struct {
    #as using base: Base_Entity;
    kind:     Kind;
    owner:    s32;             // who threw or built it
    velocity: Vector3;
}

// What a player can press. The names say which keys: see the top of api/world.jai.
Buttons :: enum_flags u32 {
    JUMP;
    CROUCH;
    RUN;
    USE;
    ATTACK;
    AIM;                       // the right button: the grabber
}

Input :: struct {
    #as using base: Base_Input;
    buttons: Buttons;
    pressed: Buttons;
    carry:   float;            // how far away to hold what is carried. The wheel changes it
}

MAX_ENTITIES :: 1024;

players:  [MAX_PLAYERS]  Player;  @Networked
entities: [MAX_ENTITIES] Entity;  @Networked
sky:      Sky;                    @Networked
inputs:   [MAX_PLAYERS]  Input;
