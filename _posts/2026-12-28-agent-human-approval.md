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
  - "승인을 받은 뒤에도 실행 직전과 직후에 다시 확인하는 단계를 둔다."
---

## 읽지 않고 누르는 승인 버튼

에이전트가 "메일을 보낼까요?"라고 묻고 승인 버튼만 띄우면 사람은 빠르게 누르기만 한다.
그래서 나중에 로그를 봐도 무엇을 승인했는지 기억하지 못한다.

내용을 꼼꼼히 읽고 승인해도 문제는 남는다.
잔액을 확인하고 송금을 승인했는데 실행되기 전에 잔액이 바뀔 수 있고, 거절하려고 보낸 답을 모델이 도구가 성공한 것으로 받아들일 수도 있다.

## 제안과 실행을 나누는 Propose-then-Commit

책(『AI Engineering from Scratch』)은 버튼만 띄우는 방식의 대안으로 propose-then-commit을 권한다.

1. Propose: 하려는 액션을 DB 같은 영속 저장소에 기록한다.
2. Surface: 에이전트가 아닌 사람에게 제안과 부가 정보를 보여 준다.
3. Commit: 명시적인 승인을 받은 뒤에만 실행한다.
4. Verify: 대상을 다시 읽어 실제로 반영됐는지 확인한다.

제안을 저장해 두기 때문에 승인이 이틀 뒤에 와도 앞의 작업을 다시 하지 않고 이어 갈 수 있다.
거래처에 300달러를 보내려는 에이전트라면 Propose 단계에서 이런 기록을 남긴다.

```json
{
  "proposal_id": "p-207",
  "status": "proposed",
  "action": {"tool": "transfer", "args": {"to": "vendor-31", "amount_usd": 300}},
  "intent": "12월 디자인 외주비 지급",
  "evidence": ["invoice-1182.pdf", "contract-31.pdf 3조"],
  "permissions": ["payments:write (운영 계좌)"],
  "blast_radius": "최대 300달러가 잘못된 계좌로 나간다",
  "rollback": "불가. 거래처에 반환을 요청해야 한다",
  "precondition": "운영 계좌 잔액이 1,000달러를 넘는다",
  "idempotency_key": "p-207",
  "expires_at": "2026-12-30T09:00:00Z"
}
```

승인은 이 기록 하나에만 쓴다.
승인받은 뒤에 에이전트가 금액이나 받는 곳을 바꾸면 새 제안을 만들어 다시 승인받고, 사람이 직접 고쳐서 승인했다면 고친 내용을 승인한 기록으로 남긴다.
`precondition`과 `expires_at`은 책이 꼽은 항목은 아니지만, 승인이 늦게 왔을 때 그대로 실행해도 되는지 판단하려고 넣었다.

### 승인이 필요한 액션의 기준

| 액션 | 승인 | 예 |
| --- | --- | --- |
| 되돌리기 어려운 액션 | 항상 | 송금, 외부 발송, 운영 DB 변경, 파일 삭제 |
| 되돌릴 수 있는 액션 | 상황에 따라 | 로컬 파일 수정, 스테이징 변경 |
| 읽기만 하는 액션 | 불필요 | 파일 읽기, 목록 조회 |

배포와 권한 변경은 책의 목록에 없었다.
하지만 되돌리기 어렵다면 같은 기준으로 항상 승인받는 쪽에 두는 게 맞아 보인다.

"상황에 따라"인 가운데 줄은 세 가지를 물어보고 나눈다.
다른 사람이 보거나 쓰는 대상인지, 잘못됐을 때 테스트 같은 자동 검사로 알아챌 수 있는지, 되돌리는 명령이 준비돼 있는지다.
혼자 쓰는 worktree의 파일을 고치고 테스트를 돌리는 일은 셋 다 괜찮으니 승인 없이 둔다.
반면 다른 팀이 함께 쓰는 스테이징 DB의 스키마 변경은 되돌릴 수 있더라도 그 팀의 테스트를 깨뜨릴 수 있어서 승인을 받는다.

전부 승인받게 하면 더 안전할 것 같지만 읽을 시간이 따라가지 못한다.
하루에 제안이 40건 나오고 제대로 읽는 데 2분씩 걸린다고 가정하면 80분이 든다.
이 중 되돌리기 어려운 6건만 묻는다면 12분이라 끝까지 읽어 볼 만하다.
**승인 대상을 줄이는 일도 승인을 제대로 받기 위한 설계에 들어간다.**

## 판단을 돕는 승인 화면 설계

"bash를 허용할까요?"만 보고는 판단할 수 없다.
반면 "검토를 마친 `publish_release`로 2.4.0 버전을 스테이징 레지스트리에 배포할까요?"라면 무엇이 일어날지 보인다.

승인 화면에는 이 여섯 가지를 보여 준다.

- 의도: 왜 이 액션을 하려는가
- 근거 출처: 어떤 데이터를 보고 제안했는가
- 건드리는 권한: 어떤 scope, 파일, endpoint에 닿는가
- 영향 범위: 잘못되면 최악의 경우 어디까지 번지는가
- 되돌리는 방법: 되돌릴 수 없다면 그 사실을 적고 더 엄격하게 검토한다
- idempotency key: 같은 제안이 재시도돼도 한 번만 실행되게 하는 고유 값

앞의 `p-207` 기록을 그대로 늘어놓지 않고 사람이 읽을 문장으로 옮기면 이런 화면이 된다.

```text
vendor-31에 300달러를 송금할까요?

  이유        12월 디자인 외주비 지급
  근거        invoice-1182.pdf, contract-31.pdf 3조   [열기]
  사용 권한   운영 계좌 출금
  최악의 경우 300달러가 잘못된 계좌로 나간다
  되돌리기    불가. 거래처에 반환을 요청해야 한다
  실행 조건   잔액이 1,000달러를 넘을 때만 실행한다

  [거절]  [수정]  [승인]            요청 번호 p-207
```

의도와 영향 범위를 에이전트가 직접 쓰면 위험을 작게 적을 수도 있다.
그래서 금액과 받는 곳, 권한은 실제로 실행할 인자에서 뽑아 보여 주고, 에이전트가 쓴 설명과 구분한다.

여러 결과를 승인 하나로 묶지 않고, 한 대상에 받은 승인을 다음 대상에 다시 쓰지도 않는다.

### 습관적인 승인 방지

책은 아래 질문에 모두 체크해야 승인 버튼이 켜지는 방식을 제안한다.

- 이 액션이 어떤 리소스를 건드리는지 이해했는가
- 영향 범위가 받아들일 만한지 확인했는가
- 실패했을 때 되돌릴 계획이 있는가

하나라도 체크하지 못하면 더 물어보거나 거절하게 된다.

체크박스도 익숙해지면 읽지 않고 누를 수 있다.
승인까지 걸린 시간과 거절한 비율을 함께 남겨 두면 이걸 알아챌 수 있다.
읽는 데 2분은 걸릴 제안이 대부분 3초 만에 승인되고 거절이 한 건도 없다면, 승인 대상이 너무 많거나 화면이 판단에 도움이 되지 않는다고 봐야 한다.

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

LangChain에서는 도구마다 어떤 응답을 허용할지 정해 둔다.

```python
agent = create_agent(
    model=model,
    tools=[transfer, ask_user, read_invoice],
    middleware=[HumanInTheLoopMiddleware(interrupt_on={
        "transfer": {"allowed_decisions": ["approve", "edit", "reject"]},
        "ask_user": {"allowed_decisions": ["respond"]},
        "read_invoice": False,                 # 읽기만 하니 묻지 않는다
    })],
    checkpointer=checkpointer,                 # 멈춘 상태를 저장하려면 필요하다
)

# 사람이 거절했을 때: 같은 thread로 이어서 실행한다
agent.invoke(
    Command(resume={"decisions": [
        {"type": "reject", "message": "계약서와 금액이 다르다. 다시 송금하지 말 것."}
    ]}),
    config={"configurable": {"thread_id": "pay-31"}},
)
```

기다리는 호출이 여러 개면 `decisions`도 요청에 나온 순서대로 넣어야 한다.
순서가 바뀌면 거절하려던 송금에 승인이 들어갈 수 있다.

respond는 도구를 실행하지 않는다는 점이 reject와 같아서 헷갈리기 쉽다.
하지만 송금을 거절하려고 `{"type": "respond", "message": "안 돼요"}`를 보내면, 이 문장은 `transfer`가 성공하고 돌려준 결과로 모델에 전달된다.
그러면 모델은 송금이 끝났다고 보고 다음 단계로 넘어갈 수 있다.
그래서 위 설정에서는 `transfer`에 `respond`를 허용하지 않았다.

edit도 인자를 크게 고치면 모델이 계획을 다시 세우면서 도구를 여러 번 부를 수 있으니, 많이 고쳐야 한다면 거절하고 다시 제안받는 편이 안전할 것 같다.

## 실행 직전과 직후의 재확인

승인과 실행 사이에 상황이 바뀌기도 한다.
예를 들어 잔액이 1,000달러를 넘는다는 조건으로 송금을 승인했다면 실행 직전에 잔액을 다시 확인해야 한다.
idempotency key는 중복 실행만 막아 줄 뿐, 바뀐 조건까지 알아채지는 못한다.

```python
def commit(p, approved_hash, now):
    if now > p.expires_at:
        return "expired"                    # 오래된 승인은 쓰지 않는다
    if digest(p.action) != approved_hash:
        return "changed"                    # 승인한 내용과 실행할 내용이 다르다
    if get_balance() <= 1000:
        return "precondition_failed"        # 승인할 때의 조건이 깨졌다

    transfer(**p.action["args"], idempotency_key=p.idempotency_key)

    if find_transfer(p.idempotency_key) is None:
        return "unverified"                 # 보냈지만 내역에서 찾지 못했다
    return "verified"
```

승인할 때 잔액이 1,200달러였는데 그사이 500달러가 빠져나가 700달러가 됐다면, 승인을 받았더라도 `precondition_failed`로 끝난다.
이때는 다시 시도하지 않고 바뀐 잔액을 담아 새로 제안한다.

잔액을 확인한 직후 송금하기 전에 또 바뀌는 짧은 틈은 남는다.
이 틈까지 없애려면 확인과 실행을 나누지 말고, 잔액이 1,000달러를 넘을 때만 출금하라는 조건을 송금 API나 DB가 한 번에 처리하게 해야 한다.

### 실행 결과의 반영 확인

도구가 200을 돌려줘도 실제로 반영됐는지는 따로 확인한다.
메일이면 보낸 편지함에서 message ID를 찾고, DB면 바뀐 행을 다시 읽는다.

실행은 됐는데 확인에 실패한 상태도 사용자에게 보여 줘야 한다.
위 코드의 `unverified`를 실패로 표시하면 사용자가 송금을 한 번 더 요청하기 쉽다.
"송금을 요청했지만 내역에서 아직 확인하지 못했다"고 알리고, 같은 key로 내역을 다시 조회한다.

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
