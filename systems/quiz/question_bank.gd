@tool
class_name QuestionBank
extends Resource
## Field-knowledge questions (Narrative & Science owns the content).

@export var questions: Array[QuizQuestion] = []
## supply id -> amount per correct answer (from the assignment's apply_quiz_reward).
@export var reward_per_correct: Dictionary = {"food": 10, "water": 5}
## Extra reward for a perfect score.
@export var perfect_bonus: Dictionary = {"equipment": 1}


## Pass the run's "quiz" generator (GameState.quiz_rng) so the same world seed asks the same questions.
func pick(count: int, rng: RandomNumberGenerator = null) -> Array[QuizQuestion]:
	var shuffled := questions.duplicate()
	if rng:
		Seeds.shuffle(shuffled, rng)
	else:
		shuffled.shuffle()
	var result: Array[QuizQuestion] = []
	for i in mini(count, shuffled.size()):
		result.append(shuffled[i])
	return result


func reward_for(correct: int, asked: int) -> Dictionary:
	var reward := {}
	if correct <= 0:
		return reward
	for supply_id in reward_per_correct:
		reward[supply_id] = int(reward_per_correct[supply_id]) * correct
	if correct == asked:
		for supply_id in perfect_bonus:
			reward[supply_id] = reward.get(supply_id, 0) + int(perfect_bonus[supply_id])
	return reward
