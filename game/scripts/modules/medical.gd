class_name Medical extends Module
## Injuries, blood, infection, illness, body heat, sleep.

const PARTS := ["head", "chest", "belly", "left_arm", "right_arm", "left_leg", "right_leg"]

## Host: gives a player an injury. kind: "bruise", "cut", "bite", "puncture", "fracture", "burn", "frostbite", "concussion". how bad: 0 to 1
func wound(_a: Actor, _kind: String, _part: String, _bad: float, _dirty := 0.2) -> void: pass
## Host: makes a player ill. name: "food_poisoning", "parasites", "fever", "pneumonia", "cave_lung", "marsh_fever", "scurvy", "poison"
func sicken(_a: Actor, _name: String, _bad: float) -> void: pass
## Host: takes something from the bag that heals. Items with "medicine" in Items.DATA come here
func treat(_a: Actor, _on: Actor, _item: String, _part := "") -> bool: return false
func warmth(_a: Actor) -> float: return 37.0
