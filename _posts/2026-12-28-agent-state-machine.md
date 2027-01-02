---
title: "[Agent] 멈췄다가 이어지는 에이전트"
date: 2026-12-28 23:24:29 +0900
categories: [agent, study]
tags: [agent, state-machine, durable-execution, idempotency]
excerpt: "while True 루프에 숨어 있던 상태를 꺼내서 저장하고, 재개하고, 취소하는 방법 정리"
summary:
  - "while True로 짠 에이전트도 이미 상태 머신인데, 상태가 코드 안에 숨어 있어 멈추거나 되돌릴 자리가 없다."
  - "재개 방식은 마지막 상태를 불러오는 checkpoint와, 기록된 결과로 처음부터 다시 도는 replay가 있다."
  - "재개할 때 같은 일을 두 번 하지 않으려면 저장하고 실행하는 순서를 지켜야 한다."
  - "취소는 요청이 접수된 것과 실제로 멈춘 것을 구분한다."
---

## 실행은 끝났는데 기록이 없는 작업

에이전트 작업이 오래 걸리면 도중에 멈추거나, 멈춘 곳부터 이어 가거나, 취소해야 하는 때가 생긴다.

이때 일은 끝났는데 완료했다는 기록을 남기기 전에 멈추면, 이어받은 쪽은 아직 하지 않은 줄 알고 같은 일을 한 번 더 한다.
취소도 요청이 접수됐다는 응답을 받은 뒤에 작업이 끝까지 진행돼 버릴 수 있다.

## while 루프에 숨은 상태

`while True`로 짠 에이전트도 시스템 프롬프트, 메시지 기록, 대기 중인 도구 호출을 들고 있으니 이미 상태 머신이다.
**다만 상태가 코드 안에 숨어 있어서 멈추거나 되돌릴 자리가 없다.**

상태와 전이를 밖으로 꺼내면 단계마다 저장하고 사람을 기다리며 멈추는 일이 쉬워진다.
이전 시점으로 돌아가 다른 선택을 시험해 볼 수도 있다.
LangGraph는 이것을 state, node, edge로 표현한다.

### MCP Tasks, A2A와 비교한 상태 목록

공부하면서 적어 둔 상태를 두 프로토콜의 상태와 나란히 놓고, 이름과 설명을 비교해 직접 짝지어 봤다.

| 내가 적은 상태 | MCP Tasks | A2A |
| --- | --- | --- |
| created, planning | 해당 없음 | submitted |
| running, waiting_for_tool | working | working |
| waiting_for_approval | input_required | input_required, auth_required |
| completed | completed | completed |
| failed | failed | failed, rejected |
| retrying, escalated | 해당 없음 | 해당 없음 |
| 해당 없음 | cancelled | canceled |

프로토콜은 밖에서 볼 상태만 정하니 planning이나 retrying은 시스템 안에서 따로 관리하게 된다.
내가 적은 목록에는 취소 상태가 빠져 있어서 하나 추가하는 편이 좋겠다.

![A2A 작업의 상태 전이](/assets/images/posts/agent/a2a-task-lifecycle.png)

출처: [AI Engineering from Scratch](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 16 Communication Protocols. © 2026 Rohit Ghumare, [MIT License](https://github.com/rohitg00/ai-engineering-from-scratch/blob/main/LICENSE)
{: .image-source}

책(『AI Engineering from Scratch』)의 그림에는 위 표에 있는 `auth_required`가 빠져 있으니 함께 봐야 한다.

## Checkpoint와 Replay를 이용한 작업 재개

중요한 지점에서만 저장하면 그 사이에 멈춘 작업은 어디까지 했는지 알 수 없다.
그래서 상태가 바뀔 때마다 저장한다.
저장할 때는 대화뿐 아니라 도구 상태와 메모리 쓰기까지 포함해야 한다.
환불을 처리하는 에이전트가 승인을 기다리며 멈췄다면, 저장된 내용은 이런 모양이 된다.

```json
{
  "task_id": "task-81",
  "step": 4,
  "status": "waiting_for_approval",
  "messages_ref": "task-81/messages/4",
  "pending_tool": {"name": "refund", "args": {"order_id": 9001, "amount": 30000}},
  "memory_writes": ["고객이 부분 환불을 원함"],
  "lease": {"owner": "worker-2", "token": 7, "expires_at": "2026-12-28T10:05:00Z"}
}
```

`pending_tool`이 없으면 승인을 받고도 무엇을 실행하려 했는지 알 수 없어 모델을 다시 불러야 하고, 그때는 다른 금액이 나올 수도 있다.

### lease와 token을 이용한 작업 인계

작업자가 죽으면 lease(잠시 맡았다는 표시)가 만료되고, 다른 작업자가 마지막 checkpoint부터 이어받는다.
그런데 죽은 줄 알았던 작업자가 느렸을 뿐이라면 뒤늦게 깨어나 새 작업자의 기록을 덮어쓸 수 있다. 그래서 작업을 맡을 때마다 `token`을 1씩 올리고, 저장소는 현재 번호와 다른 쓰기를 거절한다.

```sql
UPDATE agent_task SET step = 5, status = 'running'
WHERE task_id = 'task-81' AND lease_token = 7;   -- 이미 8번이 맡았다면 0행
```

이 방법은 저장소에 쓰는 일만 막아 준다. 이메일 발송처럼 밖으로 나간 호출은 뒤에서 볼 idempotency key로 막아야 한다.

### Checkpoint와 Replay의 차이

재개하는 방법은 무엇을 저장해 두었는지에 따라 둘로 나뉜다.

| | Checkpoint | Replay |
| --- | --- | --- |
| 저장 대상 | 단계가 끝난 뒤의 상태 | 모든 작업의 입력과 결과 |
| 재개 방식 | 마지막 상태를 불러온다 | 처음부터 다시 실행하되, 끝난 작업은 기록된 결과를 돌려준다 |
| 예 | LangGraph | Temporal |
| 조건 | 상태를 빠짐없이 저장한다 | 순서를 정하는 코드가 매번 같은 결과를 낸다 |

LLM 호출은 비싸고 결과가 매번 다를 수 있어서, replay 방식에서는 하나의 작업(activity)으로 감싸 결과를 기록해 둔다.
그러면 이미 끝난 호출은 다시 과금되지 않는다.

### LangGraph interrupt()의 재실행 지점

책은 사람의 승인을 받으면 멈춘 바로 그 지점부터 이어진다고 설명한다.
하지만 LangGraph 공식 문서를 보면 `interrupt()`를 부른 줄이 아니라 그 노드의 처음부터 다시 실행한다.
**이 때문에 `interrupt()` 앞에 둔 코드는 두 번 돌아도 괜찮아야 한다.**

```python
# 승인 요청 메일이 재개할 때 한 번 더 나간다
def refund_node(state):
    send_approval_mail(state["order_id"])
    approved = interrupt("환불할까요?")
    return {"approved": approved}

# 메일은 앞 노드에서 끝내고, 이 노드는 기다리기만 한다
def notify_node(state):
    send_approval_mail(state["order_id"])
    return {}

def approval_node(state):
    return {"approved": interrupt("환불할까요?")}
```

노드를 나누면 재개할 때 `approval_node`만 다시 돈다. 환불도 승인 뒤의 다른 노드에서 실행한다.

## 재개와 취소에서 생기는 함정

상태를 빠짐없이 저장해도 실행한 시점과 기록한 시점, 취소를 요청한 시점과 실제로 멈춘 시점은 어긋날 수 있다.

### 같은 작업의 중복 실행 방지

승인받은 액션을 실행한 직후, 완료 상태를 저장하기 전에 프로세스가 죽었다고 하자.
재개한 쪽은 아직 실행하지 않은 줄 알고 한 번 더 실행한다.
책은 이를 막으려면 이 순서를 지키라고 권한다.

1. 실행하겠다는 의도를 먼저 저장한다.
2. idempotency key를 붙여 실행한다.
3. 대상을 다시 읽어 반영됐는지 확인한다.
4. 확인한 뒤에 완료로 바꾼다.

30,000원 환불에 적용해 보자. 1번에서 `intended` 상태와 key `task-81-refund`를 저장하고, 4번에서 `completed`로 바꾼다.
그 사이에 죽으면 환불 요청을 보내기 전이든 보낸 뒤든 저장된 상태는 똑같이 `intended`라서, 기록만 봐서는 환불됐는지 알 수 없다. 이때 같은 key로 다시 보내면 이미 처리된 환불은 그대로 두고, 안 된 환불만 실행된다.
그래서 key는 실행할 때마다 새로 만들지 않고 작업 ID와 단계 이름으로 정한다.
key는 환불 API가 지원해야 효과가 있다. 지원하지 않는 API라면 다시 실행하기 전에 반드시 조회부터 한다.

의도 기록과 key 중 하나라도 없다면 자동으로 재시도하지 않고, 실제 상태를 확인한 다음 사람이 정한다.

### 취소 요청과 취소 완료의 차이

MCP의 `tasks/cancel`은 성공해도 취소 의사를 접수한 것이라서, 작업자가 다음 확인 지점에 닿기 전에 일이 끝나기도 한다.
그래서 화면에도 "취소 요청됨"과 "취소됨"을 구분해서 보여 주는 게 맞을 것 같다.

## 저장소 선택과 도입 기준

로컬 개발에는 SQLite로 충분하지만 서버가 여러 대면 PostgreSQL처럼 함께 쓰는 저장소가 필요하다.
Redis는 빠른 대신 기본 설정에서는 일정 간격으로 스냅숏만 남기기 때문에, 갑자기 멈추면 마지막 스냅숏 이후의 상태가 사라질 수 있다. 쓰기를 차례로 기록하는 AOF를 켜면 기본 설정에서 잃는 양이 1초 정도로 줄어든다.

읽기만 하는 작업이나, 몇 분 안에 끝나고 사람을 기다리지 않는 작업에는 이런 구조가 과하다.
오래 돌린다고 에이전트가 더 정확해지지도 않으니, 비용 한도와 사람의 확인을 함께 둔다.

## 마무리

에이전트를 멈추고, 이어 가고, 취소하려면 코드 안에 숨은 상태부터 꺼내서 저장해야 한다.
다만 저장만으로는 부족하다.
실행한 직후 기록하기 전에 죽으면 같은 일을 두 번 할 수 있어서, 의도를 먼저 저장하고 idempotency key를 붙이는 순서까지 지켜야 한다.

재개 지점도 도구의 문서로 확인해야 한다.
LangGraph의 `interrupt()`처럼 멈춘 줄이 아니라 노드의 처음부터 다시 도는 경우가 있기 때문이다.

---

# Reference

- Rohit Ghumare, [*AI Engineering from Scratch*](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 11 Agent State Machines / Phase 13 MCP Tasks Extension, MCP Reliability / Phase 14 Stateful Graph Orchestration / Phase 15 Long-Running Background Agents, Checkpoints and Rollback / Phase 16 Communication Protocols
- [LangGraph Docs: Interrupts](https://docs.langchain.com/oss/python/langgraph/interrupts)
- [Redis Docs: Persistence](https://redis.io/docs/latest/operate/oss_and_stack/management/persistence/)
- [Martin Kleppmann: How to do distributed locking](https://martin.kleppmann.com/2016/02/08/how-to-do-distributed-locking.html)
