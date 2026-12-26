// offsets.h — числа из дампа StandLeo 3.8 build 7 iOS arm64
#ifndef OFFSETS_H
#define OFFSETS_H

// --- PlayerManager ---
// Dictionary<int, PlayerController> _playerById
#define OFF_PM_PLAYER_BY_ID   0x20

// --- PlayerController ---
#define OFF_PC_TEAM           0x49   // Team _team (byte)
#define OFF_PC_TRANSFORM      0x68   // Transform _transform
#define OFF_PC_BIPEDMAP       0xD0   // BipedMap <BipedMap>k__BackingField
#define OFF_PC_PLAYERID       0x100  // int <PlayerId>k__BackingField
#define OFF_PC_PHOTONPLAYER   0x108  // PhotonPlayer <Player>k__BackingField
#define OFF_PC_ISVISIBLE      0xD8   // bool <IsCharacterVisible>k__BackingField

// --- BipedMap ---
#define OFF_BM_HEAD           0x18   // Transform Head
#define OFF_BM_NECK           0x20   // Transform Neck
#define OFF_BM_SPINE          0x28   // Transform Spine
#define OFF_BM_HIP            0x80   // Transform Hip

// --- Transform (Unity) ---
// get_position / get_rotation — резолвим по RVA в рантайме
// (адреса ниже подставь из dump.cs, если есть)
#define RVA_TRANSFORM_GET_POS 0x0    // TODO: из дампа

// --- Camera (Unity) ---
#define RVA_CAMERA_GET_MAIN   0x0    // TODO: из дампа
#define RVA_WORLD_TO_SCREEN   0x0    // TODO: из дампа

#endif
