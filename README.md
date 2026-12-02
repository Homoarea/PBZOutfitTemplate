To use this, please include the following declaration in your script or README file
```
this contains script by https://github.com/Homoarea/PBZOutfitTemplate
```

## How to use
This script is based on the [PBZOutfit Framework](https://www.nexusmods.com/phantombladezero/mods/903), which dynamically attaches the SkeletalMeshComponent you wish to inject to the player character’s Mesh via a hook. Animations are driven by the SkeletalMeshComponent’s animation Blueprint, allowing for virtually any replacement without the need to rebind the original game skeleton; it utilises your character’s original skeleton, requiring only IK redirection (UE5 automatically generates IK bindings, making replacement more efficient and convenient).

1. Within your mod directory, create a Blueprint class whose parent class is SkeletalMeshComponent and name it `BP_Bind` (you can rename it by modifying the script). Set it to your SkeletalMesh (hereinafter referred to as `YourSM`)
2. Create a SkeletalMesh with LOD-disabled textures, name it `SK_Driver` and place it in the corresponding directory (ensure the directory matches the `Role.driverPath` in the script; by default, it is located at `‘/Game/Mods/<your-mod-folder>/Mesh/SK_Driver.SK_Driver’`; the `SK_Driver`’s Skeleton must point to the game’s original player character’s Skeleton)
3. Create an IK bind for `SK_Driver` and `YourSM`, and an IK retarget from `SK_Driver` to `YourSM`. Create an animation blueprint for `YourSM` (hereinafter referred to as `YourABP`). In `YourABP`, configure `Retarget Pose From Mesh`, selecting your IK RTG and ‘Retarget from parent’ (default). Set `YourABP` in `BP_Bind` so that `BP_Bind` animates in tandem with the original character.
4. (Optional) Use 3D software to add weapon-related bones such as `weapon_l` and `weapon_r` to your character. After importing into UE5.7, add the corresponding slots from the original player character’s skeleton to your character’s skeleton, using the same names. Rotate and translate `weapon_r` and `weapon_l` to the correct angles. This will ensure the weapons are attached to `BP_Bind` at the correct angles.



## TODO
1. More comprehensive documentation
2. Video tutorials