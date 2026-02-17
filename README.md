# Godot Paper Doll Character System

A 2D paper doll character rendering system for Godot 4 with spring physics and leg IK. Originally developed for "A Rat's Tail" RPG.

## Features

- **Hierarchical skeletal rig**: Pelvis → Torso → Arms/Legs with proper parenting
- **Spring physics**: Automatic secondary motion on all limbs
- **Stiffness cascade**: Torso(25) → UpperArm(15) → LowerArm(8) → Hand(4) for natural follow-through
- **Leg IK**: 2-bone solver with planted feet that stay grounded
- **Ragdoll death**: Torso/head stay connected (stiffer), limbs flop naturally
- **Equipment dropping**: Weapons/shields fall with physics on death

## Structure

```
src/character/
  character_display.gd    # Main character renderer
  character_display.tscn  # Scene with full rig
  leg_ik.gd              # 2-bone IK solver
  springy_limb.gd        # Spring physics for limbs
  paper_doll_test.tscn   # Test scene

assets/thief/            # Example character pieces
  head.png, torso.png, pelvis.png
  upper-arm.png, lower-arm.png
  upper-leg.png, lower-leg.png, foot.png
```

## Usage with SubViewport

The system renders to a SubViewport for use as billboard sprites:

```gdscript
# In your NPC entity
@onready var sub_viewport: SubViewport = $SubViewport
@onready var character_display: CharacterDisplay = $SubViewport/CharacterDisplay
@onready var sprite: Sprite3D = $Sprite3D

func _ready():
    sprite.texture = sub_viewport.get_texture()
```

## Animations

```gdscript
character_display.play_swing()  # Attack animation
character_display.play_hit()    # Take damage
character_display.play_death()  # Ragdoll death
```

## Paper Doll Combinations

With ~25 pieces per body part category:
- 25 heads × 25 torsos × 25 pelvis × etc = **1,152+ unique humanoids**

## License

MIT - Use freely in your projects.
