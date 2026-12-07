# Lecture 03 Answers

<!--
Notes for filling in (delete this comment before submitting)
- Fill every 【 】 from your own Codespace runs, or rewrite the line to match what you saw. "e.g." lines are examples, not results
- One homework level is enough; this draft covers all three. Delete any level you did not run
- Tests for everything below run without an API key: uv run pytest -q
-->

## Exercises

- Differences between the Lecture 01 (bare LLM) and agent answers: In Lecture 01, `app.ask` 【e.g. invented three levels / said it did not know】. The agent called `search_glossary` first and answered from the `homework-levels` entry: Basic (review lecture content), Implementation (write your own code), Advanced (research and experimentation), and completing any one level finishes the homework. 【Did it match the glossary exactly? Did it end with "Lecture 01"?】 The difference comes from the tool, not the model: both use `gemini-3.5-flash-lite`.
- Tool calls shown by `--trace` (tool names and arguments): For "What is the difference between LoRA and QLoRA?": 【e.g. `search_glossary({'query': 'LoRA'})`, then `search_glossary({'query': 'QLoRA'})`】. The two terms were searched separately because the `search_glossary` docstring says "Put only one term to look up in query", and INSTRUCTIONS say to always search before answering.
- Number of LLM calls for one question (`requests`): 【e.g. requests=2, tool_calls=2】. A single question took 【 】 LLM calls, against 1 for `app.ask` in Lecture 01. That is why the agent reaches the free tier's rate limit sooner.
- Tool added and the description in its docstring: `make_quiz(lecture: int)` in `app/tools.py`, registered with `agent.tool_plain(tools.make_quiz)`. It picks a random term from that lecture in the glossary and returns `{"lecture", "question": "What does “X” mean?", "answer": definition}` as JSON. If the lecture has no terms (for example `lecture=0`), it returns a message listing the lectures that do. Docstring: "Pick one term covered in the given session and return a review question with its answer. Use when the learner asks for a review question or a quiz about a session, such as "Give me one review question from Lecture 02". … Ask the learner the question first and reveal the answer only after they have tried." `--list-tools` shows it, and "Give me one review question from Lecture 02" produced 【`[tool call] make_quiz({'lecture': 2})`】.

## Homework

### Basic: change one instruction or docstring at a time

- Level attempted: Basic
- What you did: compared the course agent with three variants, each changing exactly one place, on the same two questions ("What is the difference between LoRA and QLoRA?" and the 3-homework-levels question). `scripts/lec03_compare_prompts.py` builds each variant in memory and records the tool calls, the LLM-call count and the answer (`uv run python scripts/lec03_compare_prompts.py`, written to `lectures/03/basic_results.md`). A test checks that each variant differs from the course agent in exactly one place.

| Variant | The one change |
|---|---|
| baseline | none |
| no_search_rule | INSTRUCTIONS: deleted "Always check the glossary with search_glossary before answering …" |
| multi_term_docstring | `search_glossary` docstring: "Put only one term" → "Put several terms to look up together (for example, "LoRA QLoRA")" |
| review_question_ending | INSTRUCTIONS: "End your answer by indicating the relevant session (Lecture NN)" → "End your answer with one review question" |

- Results:

【Paste the second table from lectures/03/basic_results.md (tool calls in order, requests, tool calls, tokens)】

- Observations and questions:
  - 【no_search_rule: e.g. For LoRA vs QLoRA it answered from general knowledge with no tool call (requests=1); for the course question it 【still searched / guessed】. The rule in INSTRUCTIONS is what makes it look things up, especially for terms the model thinks it knows.】
  - 【multi_term_docstring: e.g. one call `search_glossary({'query': 'LoRA QLoRA'})` instead of two. The search does substring matching, so the combined query 【still found / missed】 both entries, and the answer 【was / was not】 as complete.】
  - 【review_question_ending: e.g. the answer ended with a question instead of "Lecture NN", and 【did / did not】 call `make_quiz` to get it.】
  - The tool descriptions are part of the prompt: changing one sentence in a docstring changed the arguments the model chose, without touching any code.

### Implementation: save_learning_log with approval

- Level attempted: Implementation
- What you did:
  - `save_learning_log(title, content)` in `app/tools.py` writes `learning_log/<date>_<time>_<title>.md` and never overwrites an existing file.
  - It is registered with `requires_approval=True`, and the agent's `output_type` is `[str, DeferredToolRequests]`. When the model calls it, the run pauses and returns the pending call instead of an answer.
  - In the CLI, `run_with_approvals()` shows the tool name and arguments and asks "Allow this? [y/N]". Only `y` or `yes` approves; anything else, including no terminal, sends `ToolDenied`. It then calls `run_sync` again with `message_history=result.all_messages()` and the `DeferredToolResults`, and `usage=result.usage` so `--trace` counts the whole question.
- Results: 【e.g. `uv run python -m app.agent --trace "Save a note: LoRA trains only small adapter matrices"` → `[approval needed] save_learning_log` with title 【 】 and content 【 】 → answered `y` → `learning_log/【 】.md` created; the model replied 【 】. Repeating with `n` → no file, and the model said 【 】.】
- Observations and questions: The model chooses the title and content, so approval is also a chance to check what will be written, not just whether. 【Your question, e.g. "Should the learner be able to edit the content before approving?"】

### Advanced (a): rebuild the agent with Google ADK

- Level attempted: Advanced (a)
- What you did: created `adk_agent/glossary_agent/agent.py` and `__init__.py`. It imports `INSTRUCTIONS` and the tool functions unchanged from `app/` and passes `search_glossary`, `get_lecture_summary` and `make_quiz` to ADK's `Agent` (`save_learning_log` left out, as the level allows). Run: `PYTHONPATH=. uv run --with google-adk adk run adk_agent/glossary_agent` (ADK 2.14).
- Results — code:

| | Pydantic AI (`app/agent.py`) | ADK (`adk_agent/glossary_agent/agent.py`) |
|---|---|---|
| Instructions | `Agent(instructions=INSTRUCTIONS)` | `Agent(instruction=INSTRUCTIONS)` (singular) |
| Tools | `agent.tool_plain(func)` one at a time, after creating the agent | `tools=[func, …]` list in the constructor |
| Tool description | Function name, type hints and docstring | The same; ADK builds the same JSON schema from them |
| Model | Passed at run time (`run_sync(model=…)`), so tests can swap in `TestModel` | Fixed in the constructor (`model=MODEL`) |
| Running it | Our own CLI (`app.agent`, `--trace`, `--list-tools`) | `adk run` gives a chat loop; `adk web` gives a browser UI with event traces |
| Agent name | Not needed | Required `name`, plus an optional `description` used when agents hand off to each other |

- Results — answers: 【Ask the exercise questions in `adk run` and compare, e.g. "LoRA vs QLoRA: ADK 【also searched both terms / searched once】; the answer 【matched / differed】 in 【 】". Note that `adk run` keeps the conversation, so later questions can draw on earlier ones, unlike one-shot `app.agent`.】
- Observations and questions: The instructions and tools carried over unchanged, so the agent's behaviour is set by those two things, not by the framework. 【Your question, e.g. "How would requires_approval be done in ADK?"】
