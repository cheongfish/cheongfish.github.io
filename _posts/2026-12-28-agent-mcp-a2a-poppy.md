---
title: "[Agent] 반품 한 건으로 보는 MCP, A2A, Poppy"
date: 2026-12-28 23:32:29 +0900
categories: [agent, concept]
tags: [agent, mcp, a2a, poppy, protocol]
excerpt: "피클 차단 사례에서 출발해, 반품 한 건을 처리하는 동안 MCP와 A2A, Poppy가 각각 어디를 맡는지 따라가 본 글"
summary:
  - "Poppy는 개인 에이전트가 기업에 신원을 밝히고 사용자가 허락한 범위를 보여 주는 규격이다."
  - "반품 한 건에서 Poppy는 신원과 권한, MCP는 도구 호출, A2A는 다른 에이전트에 맡기는 일을 담당한다."
  - "Poppy의 대화 통로와 A2A는 비슷해 보이지만, Poppy는 사용자를 대신해 기업과 이야기하는 자리라 사람인지 AI인지까지 표시한다."
  - "세 규격을 다 써도 풀리지 않는 문제가 남아서, 피클이 Poppy를 도입하는 것만으로 차단이 풀리지는 않는다."
header:
  teaser: /assets/images/posts/agent/pickle-home.png
---

## 기업에 막힌 개인 에이전트

2026년 11월과 12월 사이, 개인 에이전트 피클의 접근을 막는 기업이 잇따라 나왔다.

| 기업 | 조치 | 밝힌 이유 |
| --- | --- | --- |
| 통신 3사 | 본인 확인이 필요한 대리 상담 제한 | 대리 권한을 확인할 기준이 없음 |
| 네이버 | 대리 상담 거부, 계정 로그인 차단 | 서비스 안정성, 이용자 보호 |
| 쿠팡 | 사전 승인 없는 접속, 수집, 주문, 결제 금지 | 개인정보, 안전한 쇼핑 환경 |

(2026-12-28까지 나온 보도 기준이고, 진행 중인 사안이라 바뀔 수 있다.)

경쟁을 막으려는 조치라는 비판도 함께 나왔지만, 이 글에서는 기술적인 질문 하나만 보려고 한다.
기업은 지금 접속한 게 누구이고, 무엇을 허락받았는지 어떻게 알 수 있을까?

에이전트가 사용자의 비밀번호로 로그인하면 기업은 사용자와 에이전트를 구분하지 못한다.
권한을 일부만 줄 방법도 없어서 전부 허용하거나 전부 막게 된다.
Poppy(Personal Agent Protocol)는 이 문제를 풀려고 나온 규격이고, 피클도 12월 16일에 설계 파트너로 합류한다고 발표했다.

Poppy는 [MCP](/agent-mcp/), [A2A](/agent-a2a/)와 맡는 구간이 다르다.
반품 한 건을 끝까지 따라가면 그 차이가 보인다.
Poppy는 1.0 스펙을 기준으로 했다.

재킷 하나를 반품하는 동안 쇼핑몰은 처음 보는 에이전트를 확인하고, 주문을 조회하게 해 주고, 수거는 다시 물류사에 맡겨야 한다.
그런데 세 규격을 모두 갖춰도 피클을 막은 기업이 문을 열어 준다는 보장은 없다.

## 반품 한 건으로 보는 전체 흐름

> "지난주에 산 재킷, 사이즈가 안 맞아. 반품해줘."

내 에이전트가 쇼핑몰에서 반품을 접수하고, 쇼핑몰은 물류사에 수거를 맡겨야 한다.

```mermaid
sequenceDiagram
    participant U as 나
    participant A as 내 에이전트
    participant C as 쇼핑몰
    participant L as 물류사 에이전트
    Note over U,C: Poppy (신원과 권한)
    A->>C: poppy.json 확인
    A->>U: 로그인 페이지 열기
    U->>C: 로그인, 권한 승인
    C-->>A: access token
    Note over A,C: MCP (도구 호출)
    A->>C: 주문 조회, 반품 접수
    C-->>A: 접수 결과
    Note over C,L: A2A (일 맡기기)
    C->>L: 수거 요청
    L-->>C: 작업 상태, 결과
    C-->>A: 수거 일정 안내
```

## 단계별로 보는 세 프로토콜의 역할

내 에이전트와 쇼핑몰 사이에서는 Poppy와 MCP를, 쇼핑몰과 물류사 사이에서는 A2A를 쓴다.

### 1단계 Poppy의 신원과 권한 확인

쇼핑몰은 `/.well-known/poppy.json`에 어떤 통로와 권한을 제공하는지 적어 둔다.

```json
{
  "protocol_version": "1.0",
  "organization": { "name": "Example Shop", "domain": "example.com" },
  "auth": {
    "scopes": {
      "orders:read": "See your orders, returns, and bookings.",
      "orders:write": "Exchange or return items, and change bookings."
    },
    "scope_hints": {
      "orders:read": { "changes": "none", "personal_data": true },
      "orders:write": { "changes": "irreversible", "personal_data": true }
    }
  },
  "apis": [
    { "type": "mcp", "url": "https://mcp.example.com/mcp", "description": "Orders and returns" }
  ]
}
```

에이전트는 문서에 적힌 도메인이 문서를 준 곳과 맞는지 확인하고, 반품에 필요한 `orders:read`와 `orders:write`를 요청한다.
`orders:write`에는 되돌릴 수 없는 변경이 들어 있다고 적혀 있으니, 에이전트가 이걸 보고 사용자에게 미리 알려 줄 수도 있다.

**로그인은 내 브라우저에서 쇼핑몰 페이지로 하기 때문에 에이전트에 비밀번호를 넘기지 않는다.**
권한도 일부만 승인할 수 있고, 쇼핑몰은 요청받은 것보다 넓은 권한을 주면 안 된다.

이후 요청에는 신원과 권한이 따로 실린다.
`Poppy-Session` 헤더는 어느 에이전트가 어느 사용자의 일로 왔는지를, `Authorization` 헤더는 그 계정에서 무엇을 할 수 있는지를 전한다.
둘을 나눠 두었기 때문에, 로그인하지 않은 상태에서도 어느 에이전트인지는 알 수 있다.
사용자 ID는 기업마다 다르게 만들어서 기업끼리 같은 사람인지 맞춰 볼 수 없다.

### 2단계 MCP의 주문 조회와 반품 접수

`poppy.json`의 `apis`에 MCP 서버가 적혀 있으니, 여기서부터는 평범한 MCP 호출이다.
주문을 조회하는 도구를 부르고, 재킷을 찾아 반품 도구를 부른다.

다만 요청에 `Poppy-Session` 헤더가 함께 붙는다.
token은 이 MCP 서버 전용으로 받아야 하고, 쇼핑몰은 이 token이 다른 API로 들어오면 거부해야 한다.
권한이 모자라면 `insufficient_scope`가 돌아오고, 에이전트는 필요한 권한을 받아 다시 보낸다.

이 쇼핑몰은 MCP를 쓰지만, Poppy는 API로 MCP 말고 OpenAPI도 받는다.

### 3단계 A2A의 수거 위임

반품이 접수되면 쇼핑몰은 수거를 물류사에 맡긴다.
물류사가 에이전트를 운영한다면 내부가 어떤지는 알 수 없고 수거에 며칠이 걸리는 데다, 도중에 "문 앞에 두셨나요?"라고 되물을 수도 있어서 A2A가 맞는 상황이다.

쇼핑몰은 물류사의 Agent Card를 읽고 작업을 만든 다음 상태를 따라간다.
`INPUT_REQUIRED`가 오면 답을 보내고, `COMPLETED`가 오면 결과를 읽는다.

이 과정은 내 에이전트에 보이지 않는다.
쇼핑몰이 물류사와 A2A를 쓰든 예전부터 쓰던 API를 쓰든, 내 에이전트는 쇼핑몰하고만 이야기하면 된다.

## Poppy와 헷갈리기 쉬운 규격

Poppy에도 기업의 에이전트와 메시지를 주고받는 통로가 있다.
에이전트끼리 말하는 거라면 A2A로도 되지 않을까 싶어서 스펙을 비교해 봤는데, 추적하는 대상부터 달랐다.

| | Poppy 대화 | A2A |
| --- | --- | --- |
| 참여자 | 사용자를 대신하는 에이전트와 기업 | 일을 맡기는 에이전트와 맡는 에이전트 |
| 추적 대상 | 답을 쓰는 중인지, 상담원 연결을 기다리는지, 닫혔는지 | 작업이 진행 중인지, 멈췄는지, 끝났는지 |
| 사람 | 메시지마다 사람이 썼는지 AI가 썼는지 표시한다 | 구분하는 규칙을 확인하지 못했다 |
| 장시간 작업 | 진행 중이라고 말하고, 끝나면 메시지를 더 보낸다 | Task의 상태로 남긴다 |

Poppy 대화는 고객센터 창구에 가까워서, 상담원에게 넘기는 방법과 사용자가 직접 끼어들어 말하는 방법까지 스펙에 들어 있다.
반면 A2A는 업무를 발주하는 쪽에 가까워서, 반품 사례라면 나와 쇼핑몰 사이에는 Poppy가, 쇼핑몰과 물류사 사이에는 A2A가 어울린다.

### Poppy와 MCP 인가

MCP에도 OAuth 기반 인가가 있다.
다만 여기서 정하는 건 이 MCP 서버를 쓸 token을 어떻게 받는지다.
Poppy는 이걸 가져다 쓰면서, 로그인하지 않았을 때도 어느 에이전트인지 밝히는 방법과 API, 웹사이트, 대화를 하나의 세션으로 잇는 방법을 더했다.
MCP만 지원하는 client는 Poppy 없이 MCP 인가로 로그인해도 된다.

## 세 프로토콜로도 풀리지 않는 문제

- 기업이 `poppy.json`을 내고 받아 줘야 쓸 수 있는데, 네이버와 쿠팡은 확인한 시점의 Poppy 참여 명단에 없었다. 피클이 도입하는 것만으로 차단이 풀리지는 않는다.
- 신원 확인은 도메인을 가졌다는 증명까지다. 비슷한 도메인을 쓰는 에이전트를 받을지 말지는 여전히 기업이 판단해야 한다.
- 사고가 나면 누가 책임질지는 규격이 정하는 범위 밖이다. 과기정통부 간담회에서도 기업들이 신원 확인과 함께 사고 책임의 공통 기준을 요청했다.
- 통신사가 제한한 대리 상담 중 전화는 Poppy 1.0의 통로에 없다.

## 마무리

지금 접속한 게 누구이고 무엇을 허락받았는지는 Poppy로 확인할 수 있지만, 그 에이전트를 받아 줄지는 여전히 기업이 정한다.

**셋은 한 요청이 지나가는 동안 서로 다른 구간을 맡기 때문에 같이 쓸 수 있다.**
내 AI 앱에 도구를 붙일 때는 MCP, 다른 팀이나 회사의 에이전트에 일을 맡길 때는 A2A가 필요하다.
고객의 개인 에이전트를 확인하고 받을 때는 Poppy를 쓰면서 필요하면 API로 MCP를 붙인다.

---

# Reference

- [Personal Agent Protocol Specification 1.0](https://personalagentprotocol.org/docs/1.0/spec)
- [WorkOS: What is Poppy?](https://workos.com/blog/what-is-poppy-personal-agent-protocol)
- [A2A Protocol Specification](https://a2a-protocol.org/latest/specification/)
- [MCP Specification 2026-07-28: Authorization](https://modelcontextprotocol.io/specification/2026-07-28/basic/authorization)
- 통신 3사: [AI타임스](https://www.aitimes.com/news/articleView.html?idxno=218106), [아이티데일리](https://www.itdaily.kr/news/articleView.html?idxno=243192)
- 네이버, 쿠팡: [바이라인네트워크](https://byline.network/2026/12/03_3918374/)
- 과기정통부 간담회: [진일보](https://www.jnilbo.com/news/articleView.html?idxno=90000090087)
- 피클의 Poppy 합류: [시에라](https://sierra.ai/kr/blog/pickle-joins-poppy), 참여 명단: [AI매터스](https://aimatters.co.kr/news-report/67669/)
- 경쟁 제한 논란: [더트래커](https://thetracker.co.kr/View.aspx?No=4359354)
