---
title: "[Agent] 승인 버튼만으로는 부족하다"
date: 2026-12-28 23:27:29 +0900
categories: [agent, study]
tags: [agent, human-in-the-loop, approval]
excerpt: "읽지 않고 누르는 승인을 막으려면 무엇을 보여 주고, 언제 다시 확인해야 하는지 정리"
summary:
  - "승인 버튼만 있으면 사람은 읽지 않고 누르기 쉬워서, 제안과 실행을 분리한 propose-then-commit을 쓴다."
  - "되돌리기 어려운 액션은 항상, 되돌릴 수 있는 액션은 상황에 따라 승인받고, 읽기는 승인 없이 실행한다."
  - "승인 요청에는 의도, 근거, 권한, 영향 범위, 되돌리는 방법을 담는다."
  - "승인과 실행 사이에 상황이 바뀔 수 있으니 실행 직전에 조건을 다시 확인하고, 실행 후에는 대상을 다시 읽는다."
---

에이전트가 "메일을 보낼까요?"라고 묻고 승인 버튼만 띄우면 사람은 빠르게 누르기만 한다.
그래서 나중에 로그를 봐도 무엇을 승인했는지 기억하지 못한다.

## 제안과 실행을 나누는 Propose-then-Commit

책(『AI Engineering from Scratch』)은 버튼만 띄우는 방식의 대안으로 propose-then-commit을 권한다.

1. Propose: 하려는 액션을 DB 같은 영속 저장소에 기록한다.
2. Surface: 에이전트가 아닌 사람에게 제안과 부가 정보를 보여 준다.
3. Commit: 명시적인 승인을 받은 뒤에만 실행한다.
4. Verify: 대상을 다시 읽어 실제로 반영됐는지 확인한다.

제안을 저장해 두기 때문에 승인이 이틀 뒤에 와도 앞의 작업을 다시 하지 않고 이어 갈 수 있다.

### 승인이 필요한 액션의 기준

| 액션 | 승인 | 예 |
| --- | --- | --- |
| 되돌리기 어려운 액션 | 항상 | 송금, 외부 발송, 운영 DB 변경, 파일 삭제 |
| 되돌릴 수 있는 액션 | 상황에 따라 | 로컬 파일 수정, 스테이징 변경 |
| 읽기만 하는 액션 | 불필요 | 파일 읽기, 목록 조회 |

배포와 권한 변경은 책의 목록에 없었다.
하지만 되돌리기 어렵다면 같은 기준으로 항상 승인받는 쪽에 두는 게 맞아 보인다.

## 판단을 돕는 승인 화면 설계

### 화면에 보여 줄 6가지 정보

"bash를 허용할까요?"만 보고는 판단할 수 없다.
반면 "검토를 마친 `publish_release`로 2.4.0 버전을 스테이징 레지스트리에 배포할까요?"라면 무엇이 일어날지 보인다.

- 의도: 왜 이 액션을 하려는가
- 근거 출처: 어떤 데이터를 보고 제안했는가
- 건드리는 권한: 어떤 scope, 파일, endpoint에 닿는가
- 영향 범위: 잘못되면 최악의 경우 어디까지 번지는가
- 되돌리는 방법: 되돌릴 수 없다면 그 사실을 적고 더 엄격하게 검토한다
- idempotency key: 같은 제안이 재시도돼도 한 번만 실행되게 하는 고유 값

여러 결과를 승인 하나로 묶지 않고, 한 대상에 받은 승인을 다음 대상에 다시 쓰지도 않는다.

### 습관적인 승인 방지

책은 아래 질문에 모두 체크해야 승인 버튼이 켜지는 방식을 제안한다.

- 이 액션이 어떤 리소스를 건드리는지 이해했는가
- 영향 범위가 받아들일 만한지 확인했는가
- 실패했을 때 되돌릴 계획이 있는가

하나라도 체크하지 못하면 더 물어보거나 거절하게 된다.

### HAX 가이드라인 적용

이 부분은 책에 없어서 Microsoft의 Guidelines for Human-AI Interaction에서 쓸 만한 것을 골라 승인 화면에 맞춰 해석해 봤다.
G8(Support efficient dismissal)은 거절이 승인만큼 쉬운 화면, G9(Support efficient correction)는 초안을 그 자리에서 고치는 화면으로 옮길 수 있다.
G17(Provide global controls)은 어떤 액션을 물어볼지 사용자가 정하는 설정이 된다.

## approve, edit, reject, respond의 차이

책에는 승인, 거절, 추가 확인 요청까지만 나와서, 내용을 고쳐서 승인하는 흐름은 LangChain 문서에서 찾아봤다.

| 응답 | 도구 실행 | 사용 시점 |
| --- | --- | --- |
| approve | 원래 인자로 실행 | 제안이 그대로 맞을 때 |
| edit | 고친 인자로 실행 | 조금만 바꾸면 될 때 |
| reject | 실행하지 않고 피드백 전달 | 하지 말아야 할 때 |
| respond | 실행하지 않고 사람의 답을 도구 결과로 전달 | 에이전트가 사람에게 질문했을 때 |

이 중 respond는 도구를 실행하지 않는다는 점이 reject와 같아서 헷갈리기 쉽다.
하지만 거절하려고 respond를 쓰면 모델은 도구가 성공했다고 받아들인다.
edit도 인자를 크게 고치면 모델이 계획을 다시 세우면서 도구를 여러 번 부를 수 있으니, 많이 고쳐야 한다면 거절하고 다시 제안받는 편이 안전할 것 같다.

## 실행 직전과 직후의 재확인

승인과 실행 사이에 상황이 바뀌기도 한다.
예를 들어 잔액이 1,000달러를 넘는다는 조건으로 송금을 승인했다면 실행 직전에 잔액을 다시 확인해야 한다.
idempotency key는 중복 실행만 막아 줄 뿐, 바뀐 조건까지 알아채지는 못한다.

도구가 200을 돌려줘도 실제로 반영됐는지는 따로 확인한다.
메일이면 보낸 편지함에서 message ID를 찾고, DB면 바뀐 행을 다시 읽는다.
실행은 됐는데 확인에 실패한 상태도 사용자에게 보여 줘야 한다.

## 마무리

승인 버튼이 제 역할을 하려면 사람이 무엇을 승인하는지 알고 눌러야 하고, 승인한 대로 실행됐는지도 확인해야 한다.
앞의 일은 의도와 근거, 영향 범위를 담은 승인 화면이, 뒤의 일은 실행 직전과 직후의 재확인이 맡는다.

그렇다고 모든 액션에 이 절차를 붙일 필요는 없다.
되돌리기 어려운지부터 따져서, 어렵다면 항상 승인받고 읽기만 한다면 승인 없이 실행한다.

---

# Reference

- Rohit Ghumare, [*AI Engineering from Scratch*](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 13 Skill Permissions, Sandboxes, and Trust / Phase 15 Human-in-the-Loop: Propose-Then-Commit, Checkpoints and Rollback
- [LangChain Docs: Human-in-the-loop](https://docs.langchain.com/oss/python/langchain/human-in-the-loop)
- [Microsoft HAX Toolkit: Guidelines for Human-AI Interaction](https://www.microsoft.com/en-us/haxtoolkit/library/)
