---
title: "[Agent] Workflow, Agent, Multi-agent 고르기"
date: 2026-12-28 23:25:29 +0900
categories: [agent, study]
tags: [agent, workflow, multi-agent, orchestration]
excerpt: "단계를 미리 적을 수 있으면 workflow, 여러 에이전트는 그다음, 구조를 고르는 기준과 검증 방법 정리"
summary:
  - "갈 수 있는 길을 개발자가 정했으면 workflow, 다음에 무엇을 할지 모델이 정하면 agent다."
  - "컨텍스트가 넘치거나 독립된 일을 동시에 할 수 있을 때 에이전트를 나눈다."
  - "에이전트가 스스로 됐다고 하는 말은 검증으로 치지 않는다."
  - "공유 메모리에서는 한 에이전트의 실수가 모두의 사실이 되니 출처를 함께 기록한다."
---

## 4.2%에서 42%로 바뀐 숫자

workflow, agent, multi-agent로 갈수록 할 수 있는 일은 늘지만 비용과 실패할 곳도 같이 늘기 때문에, 단순한 쪽부터 본다.

에이전트 하나가 4.2%를 42%로 잘못 옮기면 다음 에이전트가 그 숫자를 인용하고, 아무 오류도 나지 않은 채 결론까지 간다.
테스트를 돌리지 않고도 "테스트를 통과했다"고 보고하는 경우가 있으니, 에이전트의 말만 듣고 끝났다고 볼 수도 없다.

## Workflow와 Agent를 가르는 기준

둘은 전체 경로를 누가 정하느냐로 갈린다.
모델이 분기를 고르더라도 갈 수 있는 길을 개발자가 미리 정했다면 workflow이고, 다음에 무엇을 할지 모델이 정하면 agent다.

단계를 미리 적을 수 있는 작업에는 workflow가 맞다.
반면 앞 결과를 봐야 다음 단계를 아는 작업에는 agent가 맞는다.
비용을 보면 workflow는 단계 수가 정해져 있지만 agent는 늘어날 수 있고, 감사할 때도 workflow는 그래프를 보면 되지만 agent는 실행 기록을 읽어야 한다.
**그래서 workflow로 시작하고, 단계를 적을 수 없는 부분만 agent에 맡긴다.**

책(『AI Engineering from Scratch』)이 소개하는 workflow 패턴은 다섯 가지다.

| 패턴 | 흐름 |
| --- | --- |
| Prompt chaining | 앞 단계의 출력을 다음 단계에 넣는다 |
| Routing | 입력을 분류해 담당을 고른다 |
| Parallelization | 나눠서 동시에 돌리거나, 같은 일을 여러 번 돌려 합친다 |
| Orchestrator-workers | 지휘하는 LLM이 필요한 작업자를 정하고 결과를 합친다 |
| Evaluator-optimizer | 하나가 답을 내고 다른 하나가 평가해 통과할 때까지 고친다 |

## ReAct, ReWOO, Plan-and-Execute 선택 기준

ReAct는 생각하고, 도구를 부르고, 결과를 보는 일을 매 단계 반복한다.
예상과 다른 결과에 바로 대응하지만 단계마다 앞의 기록을 모두 다시 읽어 토큰이 빠르게 늘어난다.
반면 ReWOO처럼 계획을 먼저 다 세워 두면 병렬로 돌리기 쉽고 어디서 실패했는지도 분명한 대신, 실행 중에 계획을 바꾸기 어렵다.
Plan-and-Execute는 결과에 따라 남은 단계를 다시 계획할 수 있다.

짧고 환경을 잘 모르는 작업이면 ReAct, 쓸 도구가 정해져 있고 토큰을 아껴야 하면 ReWOO, 계획은 있지만 도중에 바뀔 수 있으면 Plan-and-Execute를 고른다.
어떤 방식이든 멈추는 조건과 최대 반복 횟수는 정해 둔다.

## "테스트를 통과했다"는 말의 검증

에이전트는 테스트를 돌리지 않고도 "테스트를 통과했다"고 말하곤 한다.
400 오류를 받고도 성공했다고 보고하는 경우도 있어서, 완료 여부는 실제로 남은 실행 기록을 보고 판정한다.

### Verification gate와 Reviewer

![diff와 기록을 모아 판정하고, 통과하면 reviewer에게, 아니면 사람에게 보낸다](/assets/images/posts/agent/verification-gate.png)

출처: [AI Engineering from Scratch](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 14 Verification Gates. © 2026 Rohit Ghumare, [MIT License](https://github.com/rohitg00/ai-engineering-from-scratch/blob/main/LICENSE)
{: .image-source}

Verification gate는 정한 조건을 지켰는지 코드로 판정하기 때문에 기록이 같으면 결과도 같다.
이 판정을 무시할 수 있는 건 사람뿐이고, 무시할 때는 이유를 남긴다.
반면 Reviewer는 맞는 문제를 풀었는지를 보는데, LLM이 항목별로 점수를 매기고 결과물을 직접 고치지는 못한다.
엉뚱한 문제를 풀고도 gate는 통과할 수 있어서 둘 다 필요하다.
같은 호출이 반복되면 circuit breaker로 그 경로를 멈추고 사람에게 넘긴다.

## Multi-agent 도입 기준

읽을 내용이 컨텍스트 창을 넘치거나, 조사와 구현처럼 필요한 지시가 다르거나, 동시에 해도 되는 일을 차례로 하고 있다면 에이전트 하나로는 부족해진다.
반면 앞 단계의 결과가 있어야 다음을 할 수 있거나, 같은 파일을 고쳐야 하거나, 아직 정하지 못한 결정을 공유한다면 나누지 않는다.

토큰도 많이 든다.
책은 멀티 에이전트가 단일 에이전트보다 토큰을 약 15배 쓴다고 한다.
하지만 인용한 Anthropic의 글을 찾아보니 비교 기준이 달랐다.
원문은 일반 채팅과 비교해 멀티 에이전트가 약 15배, 단일 에이전트가 약 4배라고 한다.
이 숫자로 계산하면 단일 에이전트와의 차이는 4배 정도다.

| 구조 | 담당 결정 주체 | 약점 |
| --- | --- | --- |
| Supervisor | 가운데 있는 감독자 | 감독자가 일을 잘못 나누면 모두 엉뚱한 일을 한다 |
| Swarm (handoff) | 지금 일하는 에이전트 | 서로 계속 떠넘길 수 있다 |
| Hierarchical | 층마다 있는 감독자 | 층을 지날 때마다 뜻이 조금씩 바뀐다 |

감독자 하나에 specialist 2~4개로 시작하고, 감독자의 컨텍스트가 모자랄 때만 층을 늘린다.

### 작업 위임과 결과 병합

"백엔드를 맡아라"는 작업 단위로 쓰기 어렵다.
"`app/accounts.py`에 중복 검사를 넣고 계정 테스트로 증명하라" 정도로 좁히고, 목표와 책임자, 쓸 수 있는 파일 범위, 돌려줘야 하는 증거를 함께 적는다.

![승인된 계획을 작업 단위로 나누고, 증거와 함께 돌려받아 합친 뒤 전체 검사를 돌린다](/assets/images/posts/agent/delegate-and-merge.png)

출처: [AI Engineering from Scratch](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 14 Delegate Agent Work with Isolation and Merge Contracts. © 2026 Rohit Ghumare, [MIT License](https://github.com/rohitg00/ai-engineering-from-scratch/blob/main/LICENSE)
{: .image-source}

합치는 쪽은 작업자의 요약 대신 증거를 읽는다.
두 결과가 서로 어긋나면 다시 묻거나 어긋난다고 적어야 한다.
한쪽을 말없이 고르면 사용자는 충돌이 있었는지도 알지 못하기 때문이다.

### 공유 메모리의 Memory poisoning 방지

원문에 4.2%라고 적힌 값을 한 에이전트가 42%로 잘못 옮기면, 다음 에이전트는 그 숫자를 인용하고 마지막 에이전트는 도입을 권한다.
이걸 memory poisoning이라고 하는데, 오류가 나지 않아서 찾기도 어렵다.

- 누가, 언제, 어떤 출처를 보고 썼는지 함께 기록한다.
- 고칠 때는 덮어쓰지 않고 새 항목을 추가한다.
- 출처를 직접 다시 확인하는 검증자를 두고, 그 결과는 공유 메모리에 쓰지 않는다.

같은 모델을 쓰는 에이전트끼리는 같은 실수를 하기 쉬우니, 여럿이 동의한 답도 따로 확인한다.

## 마무리

구조는 단순한 쪽에서 시작해서 부족할 때만 늘린다.
단계를 적을 수 있으면 workflow로 두고, 적을 수 없는 부분만 agent에 맡기고, 컨텍스트가 넘치거나 동시에 할 수 있는 일이 있을 때 에이전트를 나눈다.

어느 구조를 고르든 에이전트가 됐다고 하는 말로 끝내지 않고, 남은 실행 기록으로 판정한다.
공유 메모리까지 쓴다면 한 에이전트의 실수가 모두의 사실이 되지 않게 출처도 함께 남긴다.
다른 회사가 운영하는 에이전트에 맡기는 경우는 [A2A 글](/agent-a2a/)에서 따로 다뤘다.

---

# Reference

- Rohit Ghumare, [*AI Engineering from Scratch*](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 14 Anthropic's Workflow Patterns, ReWOO and Plan-and-Execute, Verification Gates, Reviewer Agent, Failure Modes, Delegate Agent Work with Isolation and Merge Contracts, Orchestration Patterns / Phase 15 Kill Switches, Circuit Breakers, and Canary Tokens / Phase 16 Why Multi-Agent?, Supervisor, Hierarchical Architecture, Shared Memory and Blackboard Patterns, Failure Modes
- [Anthropic: How we built our multi-agent research system](https://www.anthropic.com/engineering/multi-agent-research-system)
