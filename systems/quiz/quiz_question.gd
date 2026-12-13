@tool
class_name QuizQuestion
extends Resource

@export_multiline var prompt: String
@export var choices: PackedStringArray = []
@export var answer_index: int = 0


func is_correct(choice_index: int) -> bool:
	return choice_index == answer_index
