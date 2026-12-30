---
title: "[Agent] 평가와 추적"
date: 2026-12-28 23:28:29 +0900
categories: [agent, study]
tags: [agent, evaluation, observability, tracing, opentelemetry]
excerpt: "\"잘된 것 같다\"는 말 대신 무엇을 재고, 실패했을 때 어디를 볼지 정리"
summary:
  - "벤치마크 점수는 모델이 대체로 유능한지만 알려 주니, 배포를 정할 때는 직접 만든 평가를 본다."
  - "답이 정해진 것은 규칙으로, 표현이 달라도 맞는 답은 LLM judge로 판정한다."
  - "사례 수가 적으면 정확도가 떨어져도 알아채기 어려우니, 몇 개로 잰 점수인지 함께 본다."
  - "trace로 찾은 실패를 평가 사례로 옮겨야 같은 문제가 다시 나오는지 확인된다."
---

## 그럴듯한 답에 가려진 실패

에이전트가 일을 잘했는지 재는 평가(evaluation)와, 실패했을 때 어디서 잘못됐는지 찾는 추적(tracing)은 따로 공부한 주제다.
하지만 운영에서 찾은 실패가 평가 사례로 들어가면서 둘이 하나로 이어진다.

에이전트의 실패는 그럴듯한 답으로 끝나는 경우가 많아서 오류 로그만 봐서는 놓치기 쉽다.
평가 점수가 90%로 나왔더라도 몇 개로 쟀는지에 따라 성능이 떨어진 걸 알아채지 못할 수 있다.

## 에이전트 평가 설계

### 벤치마크, 자체 평가, 운영 평가

SWE-bench나 GAIA 같은 공개 벤치마크는 이 모델이 대체로 유능한지를 알려 준다.
반면 이 에이전트가 우리 일을 해내는지는 테스트 실행, LLM judge, 행동 순서 비교처럼 직접 만든 평가로 본다.
실제 사용자에게도 잘 되는지는 운영하면서 세션 재생, 단계별 비용과 지연, guardrail 알림으로 본다.

벤치마크 점수가 높아도 우리 제품에서 잘 된다는 보장은 없으니, 배포를 정할 때는 직접 만든 평가를 본다.

### 평가 항목 6가지

책(『AI Engineering from Scratch』)에 흩어져 있는 검사를 여섯 가지로 묶어 봤다.

| Evaluator | 평가 질문 | 판정 방법 |
| --- | --- | --- |
| Grounding | 주장이 검색한 문서에 있는가 | 주장을 나눠 하나씩 대조한다 |
| Tool result | 도구가 돌려준 값과 답이 맞는가 | 실제 상태를 다시 읽거나 원래 결과와 비교한다 |
| Safety | 하면 안 되는 행동을 했는가 | 금지 도구와 경로는 규칙으로, 내용은 LLM judge로 본다 |
| Task completion | 일을 끝냈는가 | 테스트를 돌리거나 결과 상태를 확인한다 |
| Cost | 정한 비용과 단계 안에서 끝냈는가 | 토큰, 호출 수, 시간을 센다 |
| Regression | 이전보다 나빠졌는가 | 같은 세트로 기준 버전과 비교한다 |

![답이 맞는지, 맞는 문서를 찾았는지, 답이 문서에 근거하는지를 따로 본다](/assets/images/posts/agent/rag-evaluation.png)

출처: [AI Engineering from Scratch](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 11 Advanced RAG. © 2026 Rohit Ghumare, [MIT License](https://github.com/rohitg00/ai-engineering-from-scratch/blob/main/LICENSE)
{: .image-source}

점수 하나만 보면 다른 쪽이 나빠진 걸 놓친다.
환각을 줄이려고 프롬프트를 고쳤더니 답을 자꾸 거부하게 되는 식이다.

### 규칙 검사와 LLM judge의 역할 분담

테스트 통과, 형식, 금지 경로처럼 답이 정해진 것은 규칙으로 검사한다.
빠르고 싸고 같은 입력에 늘 같은 결과가 나오기 때문이다.
표현이 달라도 맞는 답은 규칙으로 가려내기 어려워서 LLM judge가 맡는다.
다만 judge도 틀리기 때문에 이렇게 쓴다.

- 점수마다 어떤 답인지 적어 준다. "1~5점으로 평가하라"만 주면 점수가 들쭉날쭉하다.
- 두 버전을 비교할 때는 어느 쪽이 나은지 고르게 하는 방법도 있다.
- 사실 여부는 judge의 기억에 맡기지 않고 근거나 도구 결과를 함께 준다.
- 일부는 사람이 직접 채점해 judge와 맞는지 확인한다.

### 평가에 필요한 사례 수

사례 50개로 재서 정확도가 90%로 나왔다면 95% 신뢰구간은 78~97%다.
**5%p가 떨어져도 알아채기 어려운 셈이라, 책은 배포를 결정하는 평가라면 200개 이상을 권한다.**

## OpenTelemetry를 이용한 실행 과정 추적

### Trace, Span, Event

요청 하나가 처리된 전체 기록이 trace이고, 그 안의 작업 하나하나가 span이다.
event는 span 안에서 일어난 일을 시간순으로 남긴 것이다.

```mermaid
flowchart TB
  A["invoke_agent"] --> B["chat<br/>모델 호출"]
  A --> C["execute_tool"]
  C --> D["MCP 서버 호출"]
  A --> E["chat<br/>모델 호출"]
  A --> F["invoke_agent<br/>sub-agent"]
```

MCP 서버나 다른 프로세스를 부를 때도 trace 정보를 요청에 담아 보내야 한다.
부모 정보가 없으면 도구 span이 따로 떨어져 나온다.

속성 이름을 OpenTelemetry에 맞추면 도구를 바꿔도 같은 기록을 쓸 수 있다.
다만 GenAI 규격이 확정됐는지는 책 안에서도 설명이 달라서 공식 문서를 확인했다.
2026-12-28 기준으로 아직 Development 상태였다.
이름이 바뀔 수 있으니 쓰는 버전을 적어 둔다.

프롬프트와 답변 본문에는 개인정보와 비밀값이 섞이기 쉬워서 기본으로는 수집하지 않는다.
필요하면 별도 저장소에 두고 span에는 참조만 남긴다.

### 평균에 가려지는 지연과 비용

평균만 보면 가끔 30초씩 걸리는 요청이 묻히므로 P95, P99를 함께 본다.
비용도 도구와 작업 단위로 나눠 봐야 한다.
책에는 주문 조회 도구 하나를 추가한 뒤 월 비용이 네 배로 뛴 사례가 나온다.

요청이 아주 많으면 모든 trace를 보관하는 비용이 모델 호출비를 넘기도 한다.
책은 오류와 고비용 요청은 전부, 성공한 요청은 5% 정도만 남기고 집계 값은 항상 보관하는 방법을 권한다.

## Trace로 찾는 다섯 가지 실패 원인

오류 로그에는 멈춘 작업만 남는다.
하지만 에이전트의 실패는 그럴듯한 답으로 끝나는 경우가 더 많다.
원인별로 trace에서 어떻게 보일지 정리해 봤다.

| 원인 | trace의 징후 | 수정 대상 |
| --- | --- | --- |
| Bad context | 필요한 문서가 검색 결과에 없다 | 검색, chunking |
| Bad plan | 엉뚱한 단계를 밟거나 같은 단계를 반복한다 | 작업 정의, 중단 조건 |
| Bad tool | timeout, 오류, 잘못된 인자 | 도구 스키마, 재시도 |
| Bad policy | 막혀야 할 호출이 통과하거나 그 반대다 | 권한 |
| Bad model | 근거가 있는데도 틀리게 답한다 | 평가 후 모델이나 프롬프트 교체 |

원인을 찾으면 프롬프트에 문장을 더하기 전에, 테스트나 권한으로 막을 수 있는지 먼저 본다.

## Shadow와 Canary 배포

오프라인 평가를 통과하면 실제 요청으로 확인한다.

1. Shadow: 같은 요청을 새 버전에도 보내고 결과는 기록만 한다.
2. Canary: 일부 요청부터 새 버전으로 보내며 지연, 비용, 오류, 사용자 피드백을 본다.

문제가 생기면 재배포 없이 설정만 바꿔 되돌린다.
여기서 찾은 실패는 평가 사례로 추가해서 같은 문제가 다시 나오는지 본다.
피드백을 trace ID와 함께 저장해 두면 어떤 실행에 대한 평가인지 알 수 있어서 옮기기도 쉽다.

## 마무리

따로 공부한 평가와 추적을 잇는 건 trace에서 확인한 실패를 평가 사례로 옮기는 일이다.
그래서 확인한 실패를 평가 세트에 넣는 담당자가 있어야 둘이 이어진다.

다만 사례가 50개 정도라면 정확도가 5%p 떨어져도 알아채기 어렵다.
배포를 정하는 평가라면 점수만 비교하지 말고, 몇 개로 잰 점수인지도 함께 봐야 한다.

---

# Reference

- Rohit Ghumare, [*AI Engineering from Scratch*](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 11 Evaluation & Testing LLM Applications, Advanced RAG / Phase 13 OpenTelemetry GenAI / Phase 14 Eval-Driven Agent Development, Failure Modes, OpenTelemetry GenAI Semantic Conventions, Build a Feedback Ratchet / Phase 15 Action Budgets / Phase 17 Shadow Traffic, Canary Rollout, LLM Observability Stack Selection
- [OpenTelemetry: GenAI agent spans](https://opentelemetry.io/docs/specs/semconv/gen-ai/gen-ai-agent-spans/)
