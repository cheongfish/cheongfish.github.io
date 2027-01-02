---
title: "[Ontology] LLM과 지식그래프의 결합 방식"
date: 2027-01-01 20:35:07 +0900
categories: [onto-kg, study]
tags: [knowledge-graph, llm, graphrag, kg-enhanced-llm]
excerpt: "지식그래프를 고쳤는데도 LLM이 예전 사실을 답하는 이유와 두 기술을 결합하는 세 가지 틀"
summary:
  - "LLM은 언어를 다루는 데 강하지만 답의 근거를 확인하기 어렵고, 지식그래프는 사실을 조회할 수 있지만 만들고 유지하는 데 손이 많이 간다."
  - "결합 방식은 KG-enhanced LLMs, LLM-augmented KGs, Synergized LLMs + KGs로 나뉘고, 한 시스템이 여러 방식에 걸칠 수 있다."
  - "지식을 학습할 때 넣을지 답변할 때 넣을지는 그 지식이 바뀌는 빈도와 모델을 추가로 학습할 수 있는지를 보고 정한다."
---

## 펌프를 옮긴 뒤에도 그대로인 답변

설비 위치를 알려 주는 사내 챗봇이 있다고 해 보자. 지식그래프(Knowledge Graph, KG)에는 `(Pump17, installedIn, StationA)`라는 사실이 들어 있고, LLM은 이 내용을 학습했다. 어느 날 17번 펌프를 StationB로 옮기면서 지식그래프도 함께 고쳤는데, 챗봇은 여전히 StationA라고 답한다.

반대로 지식그래프가 현장을 따라가지 못하는 경우도 있다. 작업 기록에는 펌프를 옮겼다고 적혀 있지만, 그 문장을 읽고 그래프에 옮겨 적을 사람이 없는 상황이다.

두 경우 모두 LLM과 지식그래프를 함께 쓰면서 생긴 문제인데 고쳐야 할 곳은 다르다. 첫 번째는 그래프를 아무리 고쳐도 해결되지 않고, 두 번째를 LLM에 맡기면 이번에는 LLM이 잘못 읽은 내용이 그래프에 사실로 남을 수 있다.

## LLM과 지식그래프의 상호 보완성

LLM은 학습한 지식을 파라미터 안에 담아 둔다. 덕분에 "17번 펌프 지금 어디 있어?"처럼 편하게 물어도 알아듣지만, 그 답이 어떤 자료에서 나왔는지는 확인하기 어렵다. 반면 지식그래프는 개체(Instance)와 관계(Relation)를 트리플(Triple)로 하나씩 저장하기 때문에 `Pump17`의 위치를 직접 조회할 수 있다.

![LLM의 단점인 암묵적 지식과 환각을 지식그래프의 구조화된 지식과 정확성이 보완하고, 지식그래프의 단점인 불완전성과 언어 이해 부족을 LLM의 언어 처리와 일반화 능력이 보완한다](/assets/images/posts/ontology/s31-llm-kg-pros-cons.jpg)

왼쪽 위 LLM의 단점은 오른쪽 지식그래프의 장점이, 오른쪽 아래 지식그래프의 단점은 LLM의 장점이 채운다. 출처: [DSBA 세미나 31강](https://www.youtube.com/watch?v=6ancD8gHALc&t=88s)
{: .image-source}

지식그래프에 없는 것은 언어를 이해하는 능력이다. 작업 기록에 "17번 펌프를 StationB로 옮김"이라고 적혀 있어도 누군가 트리플로 바꿔 넣기 전까지 그래프는 이 사실을 모른다. 새로운 사실을 모으고, 중복된 개체를 정리하고, 바뀐 정보를 고치는 일이 계속 필요하다.

그림에는 정확성(Accuracy)이 지식그래프의 장점으로 적혀 있지만 여기에는 조건이 붙는다. 처음부터 틀린 트리플을 넣었다면 지식그래프도 틀린 답을 돌려준다. **지식그래프를 쓰면 답의 근거를 조회할 수 있지만, 저장된 사실이 맞는지는 따로 검증해야 한다.**

## KG-enhanced, LLM-augmented, Synergized의 구분

LLM과 지식그래프의 결합 연구를 정리한 서베이 논문 "Unifying Large Language Models and Knowledge Graphs: A Roadmap"은 결합 방식을 세 가지 틀로 나눈다. 어느 쪽이 어느 쪽을 돕는지 보면 구분하기 쉽다.

![KG-enhanced LLMs는 KG의 지식이 LLM으로 들어가고, LLM-augmented KGs는 LLM의 능력이 KG 과업에 쓰이며, Synergized LLMs + KGs는 둘이 사실 지식과 지식 표현을 주고받는다](/assets/images/posts/ontology/s31-three-frameworks.jpg)

a와 b는 화살표가 한 방향이고 c는 양방향이다. 입력이 일반 텍스트인지 KG 과업인지도 a와 b가 다르다. 출처: [DSBA 세미나 31강](https://www.youtube.com/watch?v=6ancD8gHALc&t=408s)
{: .image-source}

### KG-enhanced LLMs

KG-enhanced LLMs는 지식그래프로 LLM을 개선한다. 펌프 위치를 LLM에 학습시키거나, 질문이 들어왔을 때 관련 트리플을 찾아 함께 넣어 주는 방식이다. 모델이 어떤 사실을 알고 있는지 지식그래프로 검사하는 연구도 여기에 들어간다.

### LLM-augmented KGs

LLM-augmented KGs는 방향이 반대라서 LLM이 지식그래프의 일을 돕는다. 작업 기록에서 펌프와 장소를 찾아 트리플로 만들거나 그래프에 빠진 사실을 예측하는 일이 대표적이다. 다만 LLM이 뽑은 트리플은 원문에 근거가 있는지, `Pump17`이 기존 개체와 같은 것인지, 스키마에서 허용한 관계인지 확인한 뒤에 넣어야 한다. 형식 검사를 통과했더라도 실제 위치와 다를 수 있으니 현장 정보와도 맞춰 봐야 한다.

작업 기록 한 줄을 처리한다면 이런 식이다.

```text
[허용한 관계] installedIn(Pump, Station), inspectedBy(Pump, Person)
[작업 기록]   17번 펌프를 StationB로 옮김. 점검은 김 기사.

[LLM 출력]
(17번 펌프, installedIn, StationB)   근거: "17번 펌프를 StationB로 옮김"
(17번 펌프, inspectedBy, 김 기사)     근거: "점검은 김 기사"
(17번 펌프, movedFrom, StationA)     근거: 없음
```

세 번째는 허용한 관계도 아니고 원문에 근거도 없으니 버린다. 첫 번째는 '17번 펌프'를 `Pump17`에 연결한 뒤 `(Pump17, installedIn, StationA)`를 대신하게 한다.
이때 옛 트리플을 지우지 않고 새것만 더하면 펌프가 두 곳에 설치된 그래프가 된다.

### Synergized LLMs + KGs

Synergized LLMs + KGs에서는 둘이 정보를 주고받는다. 텍스트와 그래프의 표현을 함께 학습하는 방법도 있고, LLM이 Agent가 되어 지식그래프를 여러 번 조회하는 방법도 있다. Agent는 `Pump17`에서 시작해 어떤 관계를 따라갈지 고르고, 돌아온 결과를 본 뒤 더 찾을지 답할지 정한다. 그래프 전체를 한 번에 넣을 필요가 없는 대신, 시작 개체를 잘못 잡으면 엉뚱한 길로 가기 때문에 언제 탐색을 멈출지도 정해 두어야 한다.
예를 들어 답에 필요한 관계를 찾았거나, 정한 횟수만큼 조회했거나, 새로 나온 트리플이 없으면 멈춘다. 횟수는 예상 질문에 답하려면 관계를 몇 번 따라가야 하는지 세어 보고 정한다. "17번 펌프가 있는 곳의 담당자는?"은 `installedIn`과 담당자 관계를 거치니 두 번이면 되고, 한두 번 여유를 둔다. 끝까지 찾지 못했다면 짐작하지 않고 모른다고 답하게 한다.

## GraphRAG로 보는 분류의 겹침

그림에 a, b, c로 나란히 적혀 있어서 차례로 발전하는 단계처럼 보이기도 한다. 하지만 논문은 KG-enhanced와 LLM-augmented를 병렬 관계로 두고, 둘을 바탕으로 서로를 함께 개선하는 틀을 Synergized라고 부른다. 세미나에서도 세 분류가 발전 순서를 뜻하지 않고 서로 배타적이지도 않다고 짚는데, GraphRAG를 보면 한 시스템에 여러 분류가 걸치는 모습이 드러난다.

![GraphRAG의 Indexing Time에는 문서에서 개체와 관계를 뽑아 지식그래프와 커뮤니티 요약을 만들고, Query Time에는 커뮤니티별 답을 합쳐 전체 답을 만든다](/assets/images/posts/ontology/s31-graphrag.jpg)

보라색은 질문 전에 해 두는 작업, 초록색은 질문을 받은 뒤의 작업이다. 오른쪽의 §5는 LLM-augmented KGs, §4는 KG-enhanced LLMs를 다룬 논문의 절 번호다. 출처: [DSBA 세미나 31강](https://www.youtube.com/watch?v=6ancD8gHALc&t=2380s)
{: .image-source}

GraphRAG는 먼저 LLM으로 문서에서 개체와 관계를 뽑아 지식그래프를 만들고, 서로 가까운 개체를 커뮤니티로 묶어 요약해 둔다. LLM이 그래프를 만드는 일이니 세미나에서는 이 구간을 LLM-augmented KGs로 본다. 질문을 받으면 커뮤니티 요약마다 부분 답을 만든 뒤 하나로 합치는데, 이때는 그래프에서 나온 정보가 LLM의 답을 돕기 때문에 KG-enhanced LLMs와 연결된다.
다만 모든 요약을 훑는 이 방식(Global Search)은 "자주 반복되는 고장은?"처럼 문서 전체를 봐야 하는 질문에 맞고 비용도 많이 든다. 17번 펌프 하나를 묻는 질문이라면 그 개체 주변의 관계와 원문을 가져오는 [Local Search](https://microsoft.github.io/graphrag/query/overview/)가 맞다.

이렇게 구간을 나눠 두면 문제가 생긴 곳을 찾기도 쉬워진다. 작업 기록 전체에서 자주 반복되는 고장 유형을 물었는데 답이 이상하다면, 트리플을 잘못 뽑았을 수도 있고 요약을 합치는 과정에서 내용이 빠졌을 수도 있다. **같은 시스템이라도 어느 분류에 해당하는지는 그 구간에서 누가 누구를 돕는지에 따라 달라진다.**

## 학습 시점과 답변 시점의 지식 반영

챗봇이 계속 StationA라고 답한 것은 KG-enhanced LLMs 안에서도 지식을 넣은 시점 때문이다. 학습할 때 넣은 사실은 모델의 파라미터에 반영되므로, 나중에 지식그래프를 고쳐도 모델까지 바뀌지는 않는다.

![지식 사용 방식, 지식 갱신, 답변 생성 비용, 주요 오류를 기준으로 학습할 때 지식을 반영하는 방식과 답변할 때 제공하는 방식을 비교한 표](/assets/images/posts/ontology/s31-training-vs-inference.jpg)

두 번째 줄의 지식 갱신을 보면 왼쪽은 모델을, 오른쪽은 KG와 검색 인덱스를 고친다. 출처: [DSBA 세미나 31강](https://www.youtube.com/watch?v=6ancD8gHALc&t=1028s)
{: .image-source}

### 프롬프트에 넣는 트리플

답변할 때 지식을 넣으면 트리플과 검색 인덱스를 StationB로 고치는 것으로 갱신이 끝난다. 질문이 들어오면 '17번 펌프'를 `Pump17`로 찾고, 그 개체의 트리플을 조회해 프롬프트에 함께 넣는다.

```text
아래 사실만 근거로 답하라. 사실에 없으면 모른다고 답하라.

[사실]
(Pump17, installedIn, StationB)  출처: 작업 기록 2026-12-20

[질문] 17번 펌프 지금 어디 있어?
[답변] StationB에 있습니다. (작업 기록 2026-12-20)
```

모델이 StationA로 학습했더라도 눈앞의 사실을 보고 답하게 하는 것이다. 지시를 적었다고 늘 따르는 건 아니라서, 답에 나온 위치가 넣어 준 트리플에 있는지 코드로 한 번 더 확인하면 안전하다.

대신 질문마다 검색하고 추가 입력을 처리하는 비용이 들고, 다른 펌프를 찾아오거나 필요한 트리플을 놓치면 답도 틀릴 수 있다. 반면 학습할 때 넣으면 모델이 지식을 활용하는 법까지 훈련받기 때문에, 논문은 지식이 많이 필요한 과업의 성능에는 이쪽이 유리하다고 본다.

### 지식 변경 빈도에 따른 선택

**논문이 제시하는 기준은 지식이 바뀌는 빈도다.** 상식이나 추론 지식처럼 시간이 지나도 잘 변하지 않는 특정 분야의 지식은 학습 시점에, 자주 갱신되는 지식은 답변 시점에 넣는 쪽을 권한다. 설비 위치는 펌프를 옮길 때마다 달라지니 답변할 때 찾아오는 편이 맞다.

모델을 추가로 학습할 수 있는지도 봐야 한다. 이 논문은 2023년에 처음 공개되어 BERT와 T5까지 LLM으로 다루는데, 모델 내부를 고쳐야 하는 방법은 입출력 API만 열려 있는 모델에 적용하기 어렵다. 세미나에서도 요즘은 학습 비용이 커서 답변할 때 지식을 주는 방식으로 거의 굳어졌다고 설명한다.

둘 중 하나만 골라야 하는 것은 아니다. 서베이보다 나중에 나온 [RoG(Reasoning on Graphs)](https://arxiv.org/abs/2310.01061)는 질문에 답할 때 따라갈 관계 경로를 만들도록 모델을 학습시키고, 그 경로에 맞는 실제 사실은 지식그래프에서 찾는다. 펌프로 바꿔 보면 `installedIn`을 따라가야 한다는 것은 모델이 배우고, 그 끝이 StationA인지 StationB인지는 답변할 때 조회하는 셈이다.

## 마무리

챗봇이 옮긴 펌프의 위치를 제대로 답하게 하려면 위치를 모델에 외우게 하지 말고 질문을 받을 때 지식그래프에서 찾아오게 해야 한다. 작업 기록을 그래프에 옮기는 일은 LLM이 도울 수 있지만, 뽑아낸 트리플을 원문이나 현장 정보와 대조하는 과정은 빠질 수 없다.

두 기술을 붙인 시스템을 볼 때는 지금 누가 누구를 돕는 구간인지 먼저 나누고, 거기서 쓰는 지식이 얼마나 자주 바뀌는지 확인하면 된다. 다만 답변할 때 제대로 찾아오더라도 그래프에 적힌 위치가 틀렸다면 챗봇의 답도 틀린다.

# Reference

- [[DSBA Study] Ontology & Knowledge Graph 8주차 S31. LLM으로 KG 구축 ④ — LLM + KG 통합 로드맵 (Pan et al.)](https://www.youtube.com/watch?v=6ancD8gHALc)
- [Unifying Large Language Models and Knowledge Graphs: A Roadmap (Pan et al.)](https://arxiv.org/abs/2306.08302)
- [From Local to Global: A Graph RAG Approach to Query-Focused Summarization (Edge et al.)](https://arxiv.org/abs/2404.16130)
- [Reasoning on Graphs: Faithful and Interpretable Large Language Model Reasoning (Luo et al.)](https://arxiv.org/abs/2310.01061)
- [GraphRAG Docs: Query Engine](https://microsoft.github.io/graphrag/query/overview/)
