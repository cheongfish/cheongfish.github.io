---
title: "[Agent] Loop Engineering"
date: 2026-12-28 23:29:29 +0900
categories: [agent, study]
tags: [agent, loop-engineering, harness, memory]
excerpt: "사람이 매번 프롬프트를 넣는 대신 에이전트가 스스로 도는 구조, loop engineering을 읽고 남긴 기록"
summary:
  - "loop engineering은 에이전트에게 프롬프트를 넣는 사람의 자리를 시스템으로 바꾸는 일이다."
  - "automations, worktrees, skills, connectors, sub-agents 다섯 가지에 메모리가 더해진다."
  - "모델은 실행 사이에 모든 것을 잊으니 메모리는 컨텍스트가 아니라 파일에 둔다."
  - "반복되는 문제는 채팅에서 바로잡고 끝내지 않고, 다음 실행에도 적용되는 곳으로 옮긴다."
---

## 다음 실행에서 사라지는 교정

Addy Osmani는 loop engineering을 에이전트에게 프롬프트를 넣는 사람의 자리를 시스템으로 바꾸는 일이라고 설명한다.
그의 글 "Loop Engineering"을 읽고 적어 둔 메모에, 책(『AI Engineering from Scratch』)에서 찾은 내용을 붙였다.

사람이 자리를 비우면 채팅으로 그때그때 바로잡던 방식은 통하지 않는다.
한 번 바로잡은 내용이 다음 실행까지 이어지지 않는 데다, 지침에 한 줄 더 적는 것으로 해결되지 않는 문제도 있다.

## Loop Engineering의 여섯 가지 요소

| 요소 | 역할 | 책에서 찾은 설명 |
| --- | --- | --- |
| Automations | 스케줄에 따라 스스로 할 일을 찾고 분류한다 | cron, 이벤트, queue가 에이전트를 깨운다 |
| Worktrees | 병렬로 일하는 에이전트끼리 충돌하지 않게 한다 | 파일은 나눠 주지만 설계 충돌은 막지 못한다 |
| Skills | 추측으로 메울 프로젝트 지식을 적어 둔다 | 필요할 때만 들어오는 지침이고, 권한을 주지는 않는다 |
| Plugins, connectors | 이미 쓰는 도구에 연결한다 | MCP 서버로 도구를 연결한다 |
| Sub-agents | 한쪽이 만들고 다른 쪽이 검증한다 | 만드는 쪽과 검토하는 쪽을 나눈다 |
| Memory | 완료한 것과 다음 할 것을 대화 밖에 보관한다 | 채팅 대신 저장소 파일에 상태를 남긴다 |

책은 이 여섯 가지를 하나의 방법론으로 묶지 않고 장마다 따로 설명한다.

메모리는 너무 단순해 보였다.
**하지만 모델은 실행 사이에 모든 것을 잊기 때문에 오래 도는 에이전트는 모두 여기에 의존한다.**
에이전트가 잊어도 저장소에는 남는다.

### Loop, Hook, Skill의 구분

처음 읽었을 때는 loop를 harness보다 상위 계층이라고 생각했다.
harness는 rules, hooks, skills로 에이전트가 방향을 잃지 않게 하는 것이고 사실상 plugin과 같다고 봤다.

하지만 책을 보니 harness라는 말의 범위를 사람마다 다르게 쓴다고 해서, 용어 대신 기능으로 나눠 봤다.

- loop: worker를 깨우는 trigger와, 실행 사이에 남는 상태
- hook: 호출 앞뒤에 끼우는 함수
- skill: 필요할 때 불러오는 지침

실제로 만들 때도 어느 쪽이 상위인지 따지기보다 이렇게 나누는 편이 더 도움이 될 것 같다.

## 파일 세 개로 만드는 에이전트 메모리

책이 소개하는 가장 작은 구성은 파일 세 개다.

- `AGENTS.md`: 짧은 안내판으로 두고, 자세한 규칙은 다른 문서로 보낸다.
- `agent_state.json`: 지금 작업, 고친 파일, 가정, 막힌 점, 다음 할 일을 적는다.
- `task_board.json`: 할 일 목록과 상태, 담당, 완료 조건을 적는다.

석 달 뒤 다시 돌려도 쓸모 있는 내용만 남기고, 대화 원문은 넣지 않는다.
스키마로 검사해서 잘못된 값은 저장하지 않고, 임시 파일에 다 쓴 뒤 이름을 바꿔서 쓰다 만 파일이 남지 않게 한다.

세션을 끝낼 때는 한 일, 바꾼 파일, 실패한 시도, 남은 위험, 다음 첫 행동을 넘긴다.
이 중 이어받는 쪽에 가장 필요한 건 다음 첫 행동이다.

메모에는 RBAC로 디렉토리와 메모리마다 권한을 나누는 방식이 필요하다고 적어 두었다.
하지만 읽은 장에서는 그런 방법을 찾지 못했다.
가장 가까운 건 작업마다 쓸 수 있는 경로를 정해 두는 scope contract였다.

## 반복되는 교정의 시스템 반영

채팅에서 바로잡은 내용은 그 실행에만 남기 때문에, 같은 문제가 반복되거나 결과가 심각하면 다음 실행에도 적용되는 곳으로 옮긴다.

![교정한 내용의 원인을 찾아, 가장 앞에서 막을 수 있는 곳으로 옮긴다](/assets/images/posts/agent/correction-routing.png)

출처: [AI Engineering from Scratch](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 14 Turn Every Agent Correction into a System Improvement. © 2026 Rohit Ghumare, [MIT License](https://github.com/rohitg00/ai-engineering-from-scratch/blob/main/LICENSE)
{: .image-source}

| 반복되는 문제 | 반영 위치 |
| --- | --- |
| 결과가 틀린다 | 테스트, 평가 |
| 범위를 벗어난다 | scope, 권한 |
| 설정이나 명령을 자꾸 틀린다 | 자동화, 도구 |
| 형식이 다르다 | 예시와 검사기 |
| 우리만 아는 관례를 모른다 | 지침 |

지침에 한 줄 더 적는 방법은 우리만 아는 관례를 모를 때만 맞다.
규칙도 낡기 때문에 구조가 바뀌었거나, 더 확실한 검사가 생겼거나, 오랫동안 같은 문제가 없었다면 지운다.

## 무인 실행에 필요한 안전장치 4가지

- 반복 횟수, 비용, 시간 한도를 각각 둔다.
- 에이전트가 바꿀 수 없는 곳에 멈춤 스위치를 둔다.
- 되돌릴 수 없는 액션은 승인을 기다리게 한다.
- 만든 에이전트가 자기 결과를 통과시키지 못하게 한다.

## 마무리

시리즈의 앞선 글에서 본 도구와 상태, 권한, 승인, 평가를 사람이 매번 챙기지 않아도 돌아가게 엮는 일이 loop engineering이다.
모델은 실행 사이에 모든 것을 잊으니 상태는 파일에 남기고, 채팅에서 바로잡은 내용도 테스트나 권한, 지침으로 옮겨야 다음 실행에 적용된다.
사람 없이 도는 만큼 반복 횟수와 비용, 시간 한도를 두고, 되돌릴 수 없는 액션은 여전히 승인을 기다리게 한다.

---

# Reference

- [Addy Osmani: Loop Engineering](https://addyosmani.com/blog/loop-engineering/)
- Rohit Ghumare, [*AI Engineering from Scratch*](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 13 Agent Skills / Phase 14 The Minimal Agent Workbench, Repo Memory and Durable State, Multi-Session Handoff, Scope Contracts and Task Boundaries, Turn Every Agent Correction into a System Improvement / Phase 15 Action Budgets, Kill Switches, Human-in-the-Loop
- GeekNews 관련 글: [1](https://news.hada.io/topic?id=30336), [2](https://news.hada.io/topic?id=30301), [3](https://news.hada.io/topic?id=30390)
