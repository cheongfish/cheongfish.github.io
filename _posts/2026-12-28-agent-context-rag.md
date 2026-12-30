---
title: "[Agent] Context Engineering과 RAG"
date: 2026-12-28 23:23:29 +0900
categories: [agent, study]
tags: [agent, context-engineering, rag]
excerpt: "컨텍스트 창을 예산으로 보고, 필요한 정보를 찾아 알맞은 자리에 넣는 방법 정리"
summary:
  - "시스템 프롬프트, 도구 정의, 문서, 대화 기록이 한 창을 나눠 쓰니 컨텍스트 창은 예산처럼 관리한다."
  - "모델은 긴 컨텍스트의 가운데를 놓치기 쉬워서, 중요한 지시는 맨 앞에, 가장 관련 있는 근거는 맨 뒤에 둔다."
  - "embedding 검색과 키워드 검색은 놓치는 것이 달라서 함께 돌리고, reranker로 후보를 줄인다."
  - "답이 틀렸을 때는 정답 조각이 검색 결과에 있었는지부터 보고 고칠 곳을 정한다."
---

## 정답을 넣어 줘도 틀리는 답변

에이전트에 문서를 많이 보여 준다고 답이 꼭 좋아지지는 않고, 관련 없는 내용이 답을 틀린 쪽으로 끌고 가기도 한다.
에이전트에 무엇을 보여 줄지 정하는 일이 context engineering이고, 그 재료를 찾아오는 방법이 RAG다.

찾아오는 일에도 함정이 있다.
뜻이 비슷한 문서는 잘 찾는 검색이 오류 코드 하나는 놓치기도 하고, 정답이 적힌 조각을 넣었는데도 답이 틀릴 때가 있다.
둘 다 틀린 답으로 끝나지만 고쳐야 할 곳은 서로 다르다.

## 예산으로 보는 컨텍스트 창

시스템 프롬프트, 도구 정의, 검색한 문서, 대화 기록, 답변에 쓸 토큰이 한 창을 나눠 쓴다.
도구 50개를 등록하면 정의만으로 수천 토큰이 들어서 문서와 대화가 들어갈 자리가 줄어든다.

모델은 긴 컨텍스트의 앞과 뒤는 잘 찾지만 가운데 있는 내용은 놓치기 쉽다(lost-in-the-middle).
**그래서 자리가 남아도 다 채우지는 않고, 중요한 지시는 맨 앞에, 질문과 가장 관련 있는 근거는 맨 뒤에 둔다.**

## RAG 파이프라인의 구조

![위는 문서를 미리 저장하는 indexing, 아래는 질문이 올 때 도는 querying](/assets/images/posts/agent/rag-pipeline.png)

출처: [AI Engineering from Scratch](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 11 RAG. © 2026 Rohit Ghumare, [MIT License](https://github.com/rohitg00/ai-engineering-from-scratch/blob/main/LICENSE)
{: .image-source}

문서를 미리 잘라 embedding으로 저장해 두고(indexing), 질문이 오면 가까운 조각을 찾아 프롬프트에 붙인 뒤 답하게 한다(querying).
문서가 바뀌면 다시 indexing하면 되고 어떤 조각을 썼는지도 남기 때문에, 사실을 묻는 용도라면 fine-tuning보다 다루기 쉽다.

### 문서를 자르는 네 가지 방식

조각이 너무 작으면 "지난 분기에 15% 늘었다"에서 무엇이 늘었는지 알 수 없고, 너무 크면 여러 주제가 섞여 검색이 흐려진다.
책(『AI Engineering from Scratch』)은 256~512 토큰에 50 토큰을 겹치는 설정에서 시작하라고 권한다.

| 방식 | 자르는 기준 |
| --- | --- |
| Fixed-size | 정해진 토큰 수 |
| Semantic | 문단, 절, 헤더 같은 자연스러운 경계 |
| Recursive | 큰 경계부터 시도하고, 크면 더 작은 경계로 내려간다 |
| Parent-child | 작은 조각으로 찾고, 그 조각이 속한 큰 조각을 넘긴다 |

![질문과 맞는 128토큰 조각을 찾고, 그 조각이 속한 512토큰 조각을 넘긴다](/assets/images/posts/agent/parent-child-chunking.png)

출처: [AI Engineering from Scratch](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 11 Advanced RAG. © 2026 Rohit Ghumare, [MIT License](https://github.com/rohitg00/ai-engineering-from-scratch/blob/main/LICENSE)
{: .image-source}

Parent-child는 찾을 때와 읽을 때의 적당한 크기가 다르다는 점을 그대로 이용한 방식이다.

### Hybrid search와 Reranking

embedding 검색은 "구독 취소"로 "요금제 해지" 문서를 찾아 주지만 `E-4021` 같은 오류 코드는 놓칠 수 있다.
BM25 같은 키워드 검색은 그 반대다.
그래서 둘을 같이 돌리고 순위를 합친다(hybrid search).

그다음 후보 50개 정도를 reranker에 넣어 5개로 줄인다.
reranker는 질문과 문서를 함께 읽어서 정확하지만 느리기 때문에, 전체 문서가 아니라 추려 낸 후보에만 쓴다.

질문이 모호하면 검색어를 먼저 고치기도 한다.
LLM으로 질문을 다시 쓰거나, 가상의 답을 만들어 그 답과 비슷한 문서를 찾는 HyDE를 쓴다.
대신 LLM 호출이 한 번 늘어난다.

## 장기 메모리와 저장소 선택

지금 대화는 창 안에 있지만, 장기 메모리는 창 밖에 저장해 두었다가 필요할 때 도구로 불러온다.
MemGPT는 이 관계를 RAM과 디스크에 비유한다.

메모리는 쌓이기만 하면 오래된 사실이 검색을 방해하고, 공격자가 심은 문장이 다음 세션에 다시 읽힐 수도 있다.
그래서 주기적으로 정리하고, 저장할 때 어느 세션의 몇 번째 대화에서 나왔는지 함께 남긴다.

이런 메타데이터는 검색하기 전에 범위를 줄여 준다.
"지난달에 보안 정책이 어떻게 바뀌었나"라는 질문에서 날짜로 먼저 거르지 않으면, 2년 전 문서가 비슷하다는 이유로 올라올 수 있다.

저장소는 질문에 맞춰 고른다.
"지난주에 무슨 이야기를 했나"는 Vector, "이 사용자의 전화번호는"은 Key-value, "같은 청구처를 쓰는 고객은 누구인가"는 Graph가 맞는다.

세션이 바뀌어도 계속 쓰는 사용자 취향이나 프로젝트 설정은 메모리에 두고, 문서처럼 원본이 바뀌는 내용은 매번 검색하는 쪽으로 나누면 될 것 같다.

## RAG 오답의 원인 분석

정답 조각이 검색 결과에 없으면 chunking이나 검색을 고치고, 결과에는 있는데 답이 틀렸다면 프롬프트나 순서를 고친다.
관련 없는 조각은 자리를 차지하면서 답을 틀린 쪽으로 끌고 가기도 하니, 점수가 낮은 조각은 버린다.

근거와 답이 맞는지는 답을 주장 단위로 나눠 하나씩 대조한다.
조각에는 60일이라고 적혀 있는데 답이 90일이면 faithfulness 실패다.

Claude 공식 문서는 긴 문서를 다룰 때 관련 문장을 먼저 그대로 뽑게 하고, 그 인용을 근거로 답하게 하라고 안내한다.

## 마무리

컨텍스트 창은 예산이라서 필요한 정보를 찾는 것만큼 덜어 내는 일도 신경 써야 한다.
reranker로 후보를 줄이고 점수가 낮은 조각을 버리는 것도 그래서다.
답이 틀렸을 때는 이 순서로 보면 고칠 곳을 좁힐 수 있다.

- 정답 조각이 검색 결과에 있었나? 없었다면 chunking이나 검색을 고친다.
- 있었는데도 답이 틀렸나? 프롬프트나 순서를 고친다.
- 답의 주장이 조각에 적힌 내용과 맞나? 주장 단위로 나눠 대조한다.

---

# Reference

- Rohit Ghumare, [*AI Engineering from Scratch*](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 11 Context Engineering, RAG, Advanced RAG / Phase 14 Agent Memory, Hybrid Memory
- [Claude Docs: Reduce hallucinations](https://platform.claude.com/docs/en/test-and-evaluate/strengthen-guardrails/reduce-hallucinations)
