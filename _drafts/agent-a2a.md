---
title: "[Agent] A2A"
categories: [agent, concept]
tags: [agent, a2a, protocol, multi-agent]
excerpt: "소스를 볼 수 없는 남의 에이전트에 일을 맡겨야 했던 Eon의 사례로 A2A의 구조와 한계를 정리한 글"
summary:
  - "A2A는 서로 다른 곳에서 만든 에이전트가 내부를 공개하지 않고 일을 맡기고 결과를 받는 규격이다."
  - "Agent Card로 상대를 확인하고, 상태가 있는 Task로 일을 추적하고, 결과는 Artifact로 받는다."
  - "Eon은 A2A를 운영에 쓰면서 60초 timeout, 오류가 났는데도 지어낸 답, 상대 에이전트의 컨텍스트 초과를 겪었다."
  - "한 프로세스 안에서 도는 에이전트라면 함수 호출로 충분하고, 남이 운영하는 에이전트를 부를 때 A2A가 필요해진다."
---

클라우드 데이터 회사 Eon은 사내 질문에 답하는 어시스턴트 Buzz를 운영한다.
질문이 들어오면 앞단의 에이전트가 담당을 골라 넘기는 구조인데, 스무 개쯤 되는 담당 에이전트는 같은 서비스 안에서 돌기 때문에 함수 호출로 충분했다.

문제는 밖으로 나가야 하는 에이전트 셋이었다.

| 에이전트 | 같이 둘 수 없는 이유 |
| --- | --- |
| Triage agent | 운영 환경의 credential을 갖고 있고, 백엔드와 함께 배포된다 |
| Eon agent | 데이터의 의미를 정의한 층을 맡고, 데이터 모델이 바뀔 때 배포된다 |
| 고객사가 만든 agent | Eon이 쓰지 않는 프레임워크로 만들었고, 소스를 볼 수도 없다 |

앞의 둘은 전용 HTTP API를 만들어도 됐겠지만, 마지막은 가져다 쓸 방법이 없고 **부르는 것만 가능하다.**
Eon이 고른 게 A2A(Agent2Agent)였다.
이번 글에선 이 사례를 따라가면서 A2A가 무엇을 정해 주고 무엇은 정해 주지 않는지 정리해보려고 한다.

설명은 A2A 1.0을 기준으로 썼고, Eon은 글을 쓴 2026년 8월에 0.3을 쓰고 있었다.
도구를 연결하는 규격은 [MCP 글](/agent-mcp/)에 정리해 두었으니 먼저 보고 오는 것을 추천한다.

## MCP와 A2A의 차이

MCP는 도구를 부르고 결과를 받는 규격이라서, 스스로 판단하며 몇 시간씩 일하고 도중에 되묻기도 하는 상대를 도구 호출 하나로 다루기는 어렵다.

| | MCP | A2A |
| --- | --- | --- |
| 연결 대상 | 에이전트와 도구 | 에이전트와 에이전트 |
| 위임 단위 | 도구 호출 하나 | 상태가 있는 작업(Task) |
| 상대의 내부 | 도구 이름과 인자가 보인다 | 보이지 않는다 |

Eon은 둘을 함께 쓰면서 **답의 의미를 누가 책임지느냐**로 나눈다.
부른 쪽이 결과를 해석하면 MCP, 상대가 해석까지 끝내서 답하면 A2A다.
A2A로 일을 받은 에이전트가 안에서는 MCP로 도구를 부르기도 한다.

## A2A의 동작 흐름

![Agent Card를 읽고 메시지를 보내 작업을 만든 뒤, 조회나 스트리밍으로 결과를 받는다](/assets/images/posts/agent/a2a-sequence.png)

출처: [AI Engineering from Scratch](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 16 Communication Protocols. © 2026 Rohit Ghumare, [MIT License](https://github.com/rohitg00/ai-engineering-from-scratch/blob/main/LICENSE)
{: .image-source}

상대의 카드를 읽고, 메시지를 보내 작업을 만들고, 조회(polling)나 스트리밍으로 결과를 받는다.

### Agent Card로 상대 찾기

에이전트가 무엇을 할 수 있고 어떻게 부르는지 적은 JSON이고, `/.well-known/agent-card.json`에 둔다.
이름과 설명, 주소와 통신 방식(`supportedInterfaces`), 스트리밍 지원 여부(`capabilities`), 맡길 수 있는 일(`skills`) 등이 들어간다.

Eon은 카드에 적힌 `skills`를 읽어 `ask_<agent>`라는 도구를 자동으로 만든다.
고객사 관리자가 URL과 인증 정보만 넣으면 새 에이전트가 붙으니, 연결할 때마다 코드를 배포하지 않아도 된다.

### Task 상태와 다음에 할 일

| 구분 | 상태 | 후속 조치 |
| --- | --- | --- |
| 진행 중 | `SUBMITTED`, `WORKING` | 기다린다 |
| 멈춤 | `INPUT_REQUIRED`, `AUTH_REQUIRED` | 정보나 인증을 보낸다 |
| 끝남 | `COMPLETED`, `FAILED`, `CANCELED`, `REJECTED` | 결과를 읽는다 |

실제 값에는 `TASK_STATE_`가 앞에 붙는다.
끝난 작업은 바뀌지 않기 때문에, 이어서 할 일이 생기면 같은 `contextId`로 새 작업을 만든다.

### SendMessage 요청 예시

보내는 말은 Message, 받는 결과물은 Artifact이고 둘 다 Part로 이뤄진다.

```http
POST /a2a HTTP/1.1
Host: research.example.com
Content-Type: application/json
A2A-Version: 1.0

{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "SendMessage",
  "params": {
    "message": {
      "messageId": "msg-001",
      "role": "ROLE_USER",
      "parts": [{"text": "Summarize this paper."}]
    }
  }
}
```

`A2A-Version`을 빼면 서버는 0.3 요청으로 읽는다.
통신 방식은 JSON-RPC, gRPC, HTTP+JSON 세 가지고 담는 데이터는 같다.

### 0.3과 1.0의 이름 차이

검색하면 나오는 예제 중에는 0.3 기준인 것이 많아서, 이름이 다르면 버전부터 확인하는 게 좋다.

| | 0.3 | 1.0 |
| --- | --- | --- |
| 메서드 | `message/send`, `tasks/get` | `SendMessage`, `GetTask` |
| 상태 | `completed` | `TASK_STATE_COMPLETED` |
| 역할 | `user`, `agent` | `ROLE_USER`, `ROLE_AGENT` |
| Part | `TextPart`, `FilePart`, `DataPart` | `Part` 하나로 통합 |
| 카드의 주소 | `url` | `supportedInterfaces[]` |
| 스트리밍 종료 | `final: true` | 스트림이 닫힌다 |

## Eon이 운영하며 겪은 세 가지 문제

Eon은 다시 고르더라도 A2A를 쓰겠다고 하면서도, 붙이고 나서 새로 생긴 문제를 세 가지 공유했다.

### 60초에 끊긴 연결

스트리밍 없이 메시지를 보내면 상대가 일을 끝낼 때까지 연결을 붙잡고 있는데, gateway가 60초에 끊어 버렸다.
스트리밍으로 바꿔 중간 상태를 계속 받으면서 해결했다.
1.0에는 바로 응답을 받고 나중에 조회하는 `returnImmediately`와, 끝나면 알려 주는 웹훅도 있다.

### 오류를 모르고 지어낸 답

상대의 오류가 내용 없는 이벤트로 도착했고, 프레임워크가 이걸 버리는 바람에 앞단 에이전트는 실패한 줄 모르고 기억으로 답했다.
지금은 오류 이벤트에 설명을 채워 넣는다.

### 상대 에이전트의 컨텍스트 초과

같은 대화가 길어지면서 상대 에이전트에 쌓인 기록이 한도를 넘었다.
대화 식별자에 회차를 붙여서, 넘치면 새 대화로 시작하게 했다.

뒤의 두 문제는 상대의 내부가 보이지 않는다는 점과 이어진다.
내부를 감춰 주는 게 A2A의 장점인데, 그만큼 상대가 실패했는지, 한도에 가까운지 알아낼 방법도 따로 챙겨야 한다.

## A2A가 정해 주지 않는 것

### 질문한 사람과 답의 근거

Eon이 직접 채워 넣은 정보도 있다.
하나는 **누가 물었는지**다. 사람에 따라 답이 달라져야 하는데, 1.0에도 질문한 사람을 적는 전용 필드가 없다고 한다.
**무엇을 보고 답했는지**도 글로 된 답만 넘어오면 받는 쪽에서 확인할 방법이 없어서, 실행한 쿼리와 데이터의 최신성을 담는 확장을 만들어 붙였다.

### 직접 챙겨야 하는 보안

보안에서는 이런 것을 챙겨야 한다.

- 권한은 요청마다 확인하고, 볼 수 없는 작업은 있다는 사실도 드러내지 않음
- `AUTH_REQUIRED`로 상태가 바뀐 것만으로 허가된 것은 아님. credential은 A2A 메시지가 아닌 별도 경로로 받기를 권장
- 웹훅 주소는 내부망을 가리키지 않는지 검사하고, 같은 알림이 두 번 와도 괜찮게 처리
- 상대가 보낸 카드와 메시지, 결과물은 신뢰할 수 없는 입력으로 다룸

## A2A를 쓸 때와 쓰지 않을 때

다른 회사나 팀이 운영하는 에이전트를 부를 때, 프레임워크가 서로 다를 때, 몇 시간씩 걸리거나 도중에 되물어야 하는 일을 맡길 때 쓴다.

반대로 두 에이전트가 한 프로세스 안에서 돌면 함수 호출로 충분하다.
아주 짧은 지연이 중요하다면 직접 RPC를 쓰는 편이 낫고, 작은 팀이 내부에서만 쓴다면 규격을 지키는 비용이 더 클 수도 있다.
Eon도 스무 개쯤은 안에 두고 셋만 밖으로 뺐다.

다시 한번 정리하자면, A2A는 내부를 모르는 에이전트에 일을 맡기는 방법을 정한 규격이다.
상대를 찾고 작업 상태를 추적하는 방법은 정해 주지만, 누가 물었고 무엇을 보고 답했는지는 직접 챙겨야 한다.

---

# Reference

- [What We Learned Putting A2A Into Production](https://aaif.io/blog/what-we-learned-putting-a2a-into-production) (Rachel Neriya Schifter, 2026-08-26)
- [A2A Protocol Specification](https://a2a-protocol.org/latest/specification/)
- [What's New in A2A Protocol v1.0](https://github.com/a2aproject/A2A/blob/main/docs/whats-new-v1.md)
- [a2a-samples](https://github.com/a2aproject/a2a-samples)
- Rohit Ghumare, [*AI Engineering from Scratch*](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 13, 16
