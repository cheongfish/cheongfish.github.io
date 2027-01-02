---
title: "[Agent] Tool Calling"
date: 2026-12-28 23:22:29 +0900
categories: [agent, study]
tags: [agent, tool-calling, function-calling]
excerpt: "모델은 호출하겠다고 말할 뿐 실행하지 않는다, tool calling의 네 단계와 스키마 설계, 재시도 정리"
summary:
  - "모델은 어떤 도구를 어떤 인자로 부를지 JSON으로 내놓고, 검증과 실행은 host가 한다."
  - "모델은 설명만 읽고 도구를 고르니, 쓰는 경우와 쓰지 않는 경우를 함께 적는다."
  - "읽기만 하는 도구와 상태를 바꾸는 도구는 위험도가 달라서 승인과 재시도 방식도 다르게 잡는다."
  - "응답을 못 받았어도 실행은 끝났을 수 있으니, 쓰기 작업은 재시도해도 되는 조건을 따로 둔다."
---

## 모델이 구분하지 못하는 비슷한 도구

tool calling은 에이전트가 외부 기능을 쓰는 기본 구조다.
function calling은 모델 API에서 쓰는 이름이고 tool calling은 그보다 넓게 부르는 말이다.
책(『AI Engineering from Scratch』)은 OpenAI, Anthropic, Gemini의 API와 MCP가 표현만 다를 뿐 모두 같은 네 단계라고 본다.

네 단계 중 모델이 맡는 건 하나뿐이라 나머지는 모델을 부르는 쪽이 챙겨야 한다.
결제가 끝난 직후 연결이 끊겨 응답을 받지 못했다면 다시 불러도 되는지, 설명이 비슷한 도구 둘을 모델이 구분하지 못하면 무엇을 고쳐야 하는지 같은 문제가 여기서 나온다.

## Tool Calling의 동작 원리

| 단계 | 처리 내용 | 담당 |
| --- | --- | --- |
| Describe | 도구의 이름, 설명, 입력 스키마를 모델에 알린다 | host |
| Decide | 바로 답할지, 어떤 도구를 어떤 인자로 부를지 고른다 | 모델 |
| Execute | 인자를 검증하고 실제 함수를 실행한다 | host |
| Observe | 결과를 대화에 붙여 모델을 다시 부른다 | host |

![모델은 tool_call만 내놓고 실행은 애플리케이션이 한다](/assets/images/posts/agent/function-calling-loop.png)

출처: [AI Engineering from Scratch](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 11 Function Calling & Tool Use. © 2026 Rohit Ghumare, [MIT License](https://github.com/rohitg00/ai-engineering-from-scratch/blob/main/LICENSE)
{: .image-source}

**모델이 맡는 건 Decide 하나뿐이라 호출하겠다는 JSON만 내놓는다.**
실제 실행은 host가 하기 때문에, 검증과 승인, timeout도 host 쪽인 Execute 단계에서 챙긴다.

### 요청과 결과 메시지의 형태

Claude API로 서울 날씨를 묻는 대화를 단계별로 보면 이렇다.
먼저 host가 도구를 설명하고(Describe), 모델은 답 대신 `tool_use` 블록을 내놓는다(Decide).

```js
// Describe: 요청의 tools에 넣는 도구 정의
{
  "name": "get_weather",
  "description": "Get current weather for a city. Do not use for forecasts.",
  "input_schema": {
    "type": "object",
    "properties": {"city": {"type": "string", "description": "e.g. Seoul"}},
    "required": ["city"]
  }
}

// Decide: 모델의 응답. stop_reason이 tool_use다
{
  "role": "assistant",
  "stop_reason": "tool_use",
  "content": [
    {"type": "tool_use", "id": "toolu_01", "name": "get_weather", "input": {"city": "Seoul"}}
  ]
}

// Observe: host가 실행한 뒤 돌려주는 결과
{
  "role": "user",
  "content": [
    {"type": "tool_result", "tool_use_id": "toolu_01", "content": "맑음, 3도"}
  ]
}
```

세 JSON 어디에도 함수를 실행한 흔적은 없다.
Execute는 두 번째와 세 번째 사이에 host의 코드 안에서 일어나고, 모델은 `tool_result`에 적힌 내용만 보고 실행됐다고 믿는다.

`tool_use`와 `tool_result`는 ID로 짝을 맞춘다.
Claude API에서는 결과가 호출 바로 다음 메시지에 와야 하고, 그 메시지 안에서도 `tool_result`가 다른 텍스트보다 앞에 있어야 한다.
순서를 어기면 400 오류가 난다.

### host가 도는 반복문

모델은 결과를 보고 도구를 또 부를 수 있어서 host는 이 과정을 반복한다.
모델이 호출을 멈추지 않을 때를 대비해 최대 반복 횟수도 정해 둔다.
코드의 `registry`는 도구를 이름으로 찾아 주는 저장소로, 바로 아래에서 다룬다.

```python
def run(messages, max_steps=10):
    for _ in range(max_steps):
        reply = call_model(messages, tools=registry.schemas())
        messages.append({"role": "assistant", "content": reply.content})
        if reply.stop_reason != "tool_use":
            return reply

        results = []
        for call in reply.content:
            if call["type"] != "tool_use":
                continue
            output, is_error = execute(call["name"], call["input"])
            results.append({"type": "tool_result", "tool_use_id": call["id"],
                            "content": output, "is_error": is_error})
        messages.append({"role": "user", "content": results})
    raise RuntimeError("최대 반복 횟수를 넘었다")
```

검증과 승인, timeout은 모두 `execute` 안에 들어간다.

### Tool Registry의 이름과 함수 연결

host는 모델이 말한 도구 이름을 실제 함수로 이어 줘야 한다.
그래서 이름으로 스키마와 handler를 찾아 주는 저장소를 두는데, 이게 tool registry다.

```python
tool = registry.get("search_docs")
result = tool.handler(query="factory method registry")
```

마침 같은 시기에 공부하던 Factory Method와 구조가 닮아 있었다.
Factory Method에서는 `EvaluatorFactory.create("grounding")`로 evaluator 객체를 생성해 `evaluate(run_result)`를 실행하고, Tool Registry에서는 `ToolRegistry.get("search_docs")`로 tool spec과 handler를 조회해 `handler(**arguments)`를 실행한다.
둘 다 이름과 계약만 알면 부를 수 있고, 구현은 몰라도 된다.
등록되지 않은 도구를 부르면 조용히 넘기지 않고, 그런 도구가 없다는 오류를 결과로 돌려준다.

## 모델이 읽기 좋은 도구 설계

모델은 설명만 읽고 도구를 고른다.
`search_contacts`와 `get_customer_details`의 설명이 둘 다 "사람을 찾는다"라면 구분할 방법이 없다.
그래서 쓰지 않는 경우까지 같이 적는다.

```text
Use when the user asks about current conditions for a specific city.
Do not use for historical weather or multi-day forecasts.
```

- 이름은 `notes_create`처럼 snake_case로 쓰고 한 번 정하면 바꾸지 않는다. 바꿔야 하면 새 이름으로 추가하고 기존 도구는 유예 기간 뒤에 없앤다.
- `action: string`으로 여러 일을 받는 도구는 쪼갠다. 책은 action 값이 셋을 넘을 때를 기준으로 잡는다.
- 값이 정해진 인자는 enum으로, ID는 pattern으로 제한한다.
- 날짜처럼 형식이 있는 인자는 설명에 예시를 넣는다.

### 고치는 방법을 알려 주는 오류 메시지

인자 검증에 실패하거나 도구가 오류를 내면 예외로 끝내지 않고 도구 결과로 돌려준다.
모델이 읽고 고칠 수 있도록 무엇이 틀렸고 어떻게 써야 하는지 적는다.

```text
BAD  : TypeError: object of type 'NoneType' has no attribute 'lower'
GOOD : Invalid input: 'city' is required. Example: {"city": "Bengaluru"}.
```

Claude API라면 이 문장을 `tool_result`의 `content`에 넣고 `is_error`를 `true`로 둔다.
앞의 반복문에서 부른 `execute` 중 검증과 오류 처리 부분만 적으면 이런 모양이 된다.

```python
def execute(name, args):
    tool = registry.get(name)
    if tool is None:
        return f"Unknown tool: '{name}'. Available: {registry.names()}", True
    problem = tool.validate(args)      # "'city' is required. Example: ..."
    if problem:
        return f"Invalid input: {problem}", True
    try:
        return tool.handler(**args), False
    except ToolError as e:             # 모델에 보여 줘도 되는 오류만 여기서 잡는다
        return str(e), True
```

오류를 돌려준다고 모델이 꼭 고쳐 부르지는 않는다.
같은 인자로 계속 실패할 수도 있어서, 같은 호출이 몇 번 이어지면 host가 끊고 사용자에게 알린다.

성공한 결과에도 API key나 개인정보가 섞일 수 있으니 모델에 돌려주기 전에 걸러 낸다.
반대 방향도 마찬가지라서, 모델이 쓴 SQL을 그대로 DB에 보내지 않는다.

## 부작용이 있는 도구의 안전장치

책은 부작용이 없는 도구를 pure, 상태를 바꾸거나 돈을 쓰는 도구를 consequential로 나눈다.
`search_docs`는 미리 불러도 문제가 없지만 `send_email`은 막아 둘 장치가 필요하다.

Meta의 "Rule of Two"도 나오는데, 신뢰할 수 없는 입력, 민감한 데이터, consequential한 행동 중 둘까지만 허용하라는 규칙이다.
책에는 한 턴 기준으로 적혀 있지만 Meta의 원문은 한 세션을 기준으로 한다.
예를 들어 외부에서 온 메일을 읽고, 사내 고객 정보를 조회하고, 답장까지 보내는 에이전트는 셋 모두에 해당한다.
Meta는 이렇게 셋이 다 필요하면 혼자 돌게 두지 말고 사람의 승인 같은 감독을 붙이라고 한다.

### Idempotency key를 이용한 중복 결제 방지

서버가 결제를 끝낸 직후 연결이 끊기면, 응답을 못 받은 쪽의 재시도가 두 번째 결제가 된다.

| 구분 | 예 | 재시도 |
| --- | --- | --- |
| 안전 | 부작용 없는 조회 | 다시 호출한다 |
| 조건부 | idempotency key가 있는 쓰기 | 같은 key와 같은 인자로 다시 호출한다 |
| 금지 | 중복을 막을 장치가 없는 쓰기 | 자동으로 재시도하지 않고 실제 상태부터 확인한다 |

요청 ID는 재시도할 때마다 바뀌기 때문에, 같은 결제라는 사실은 `checkout-7` 같은 key를 인자로 넘겨야 서버가 알 수 있다.
key는 모델에게 만들게 하지 않고 host가 주문 번호 같은 값으로 정해서 넣는다.
모델이 재시도하면서 key를 새로 지으면 서버에는 다른 결제로 보이기 때문이다.

key를 받은 서버는 처음 온 key인지부터 확인한다.

```sql
CREATE TABLE payment_request (
  idempotency_key text PRIMARY KEY,
  args_hash       text NOT NULL,
  status          text NOT NULL,   -- processing, done
  response        text
);

-- 결제하기 전에 key를 먼저 차지하고 commit한다
INSERT INTO payment_request (idempotency_key, args_hash, status)
VALUES ('checkout-7', 'a91f...', 'processing')
ON CONFLICT (idempotency_key) DO NOTHING;
```

한 행이 들어갔다면 처음 온 요청이니 결제하고, `response`에 결과를 저장한다.
0행이면 이미 온 key라서 저장된 행을 보고 정한다.

- `args_hash`가 다르면 거절한다. 같은 key로 다른 금액을 보낸 것이니 key를 잘못 쓴 요청이다.
- `done`이면 결제하지 않고 저장해 둔 `response`를 그대로 돌려준다.
- `processing`이면 앞 요청이 아직 처리 중이니, 잠시 뒤에 다시 확인하라고 답한다.

Stripe도 비슷하게 동작한다.
API v1에서는 같은 key로 다시 보내면 처음 응답을 돌려주는데, 그 응답이 500 오류였어도 그대로 돌려준다.
인자가 다르면 오류를 내고, key는 24시간이 지나면 지워질 수 있다.
그래서 하루 넘게 지난 뒤 같은 key로 재시도하면 새 결제로 처리될 수 있다.

서버가 결제사를 부른 직후 죽으면 행이 `processing`에 머문다는 문제는 남는다.
이 행은 자동으로 다시 결제하지 않고, 결제사에서 실제 상태를 조회한 뒤 `done`으로 바꾸거나 다시 시도한다.

### Idle timeout과 maximum timeout 설정

timeout은 두 개를 둔다.
idle timeout은 진행 소식이 없을 때 끊고 소식이 올 때마다 다시 센다.
반면 maximum timeout은 시작부터 재고 소식이 계속 와도 연장하지 않는다.

값은 평소 실행 시간을 재서 정한다.
5초마다 진행 소식을 보내고, 100번 중 99번은 40초 안에 끝나는 도구가 있다고 가정하자.
idle timeout을 15초로 두면 소식을 연달아 세 번 놓쳤을 때 끊고, maximum timeout을 60초로 두면 정상적인 호출은 거의 끊지 않으면서 소식만 보내고 끝나지 않는 호출을 막는다.

**timeout은 기다리기를 그만뒀다는 뜻일 뿐, 실행이 취소됐다는 뜻은 아니다.**
그래서 쓰기 도구에서 timeout이 나면 실패로 적지 않고, 위 표의 기준에 따라 재시도하거나 상태를 확인한다.

## 병렬 호출의 사용 기준

세 도시의 날씨처럼 서로 독립적인 조회는 한 턴에 같이 불러서 가장 느린 호출만큼만 기다리면 된다.
각각 0.8초, 1.2초, 2.0초가 걸린다면 차례로 부를 때는 4.0초, 같이 부르면 2.0초다.
모델을 다시 부르는 횟수도 세 번에서 한 번으로 줄어든다.

이때 끝나는 순서가 뒤섞이니 결과에는 호출 ID를 꼭 붙인다.
Claude API에서는 결과 세 개를 다음 사용자 메시지 하나에 모아서 돌려주고, 실행하지 않은 호출이 있어도 `is_error`를 붙인 결과를 넣어 짝을 맞춘다.

반면 파일을 만들고 쓰는 일처럼 순서가 있으면 병렬 호출을 끈다.

Claude의 기본값은 책 안에서도 장마다 설명이 달라서 공식 문서를 찾아봤다.
기본으로 켜져 있고 `tool_choice` 안에 `disable_parallel_tool_use: true`를 넣으면 한 응답에서 도구를 많아야 하나만 부른다.

## 마무리

tool calling에서 모델이 하는 일은 어떤 도구를 어떤 인자로 부를지 고르는 것까지다.
잘 고르게 하려면 설명에 쓰지 않는 경우까지 적고, 고른 뒤의 검증과 승인, 재시도는 host가 맡는다.

그래서 도구를 추가할 때는 읽기만 하는지, 상태를 바꾸는지부터 나눠 본다.
상태를 바꾸는데 중복을 막을 장치가 없다면 자동으로 재시도하지 않고 실제 상태부터 확인한다.

---

# Reference

- Rohit Ghumare, [*AI Engineering from Scratch*](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 11 Function Calling & Tool Use / Phase 13 The Tool Interface, Tool Schema Design, Parallel Tool Calls and Streaming with Tools, MCP Reliability / Phase 14 Tool Use and Function Calling
- [Claude Docs: Define tools](https://platform.claude.com/docs/en/agents-and-tools/tool-use/define-tools)
- [Claude Docs: Handle tool calls](https://platform.claude.com/docs/en/agents-and-tools/tool-use/handle-tool-calls)
- [Claude Docs: Parallel tool use](https://platform.claude.com/docs/en/agents-and-tools/tool-use/parallel-tool-use)
- [Stripe Docs: Idempotent requests](https://docs.stripe.com/api/idempotent_requests)
- [Meta: Agents Rule of Two](https://ai.meta.com/blog/practical-ai-agent-security/)
