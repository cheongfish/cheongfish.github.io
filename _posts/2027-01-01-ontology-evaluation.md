---
title: "[Ontology] 온톨로지 평가와 역량 질문"
date: 2027-01-01 20:32:07 +0900
categories: [onto-build, study]
tags: [ontology, competency-question, oquare, ontology-evaluation]
excerpt: "구조를 재는 OQuaRE와 질문의 전제를 검사하는 Authoring Test로 나눠 본 온톨로지 평가"
summary:
  - "온톨로지 평가는 구조가 튼튼한지 보는 평가와 만든 목적에 맞는 질문을 받을 수 있는지 보는 평가로 나뉜다."
  - "OQuaRE는 구조에서 계산한 Metric을 1~5점으로 바꾼 뒤 평균을 내서 품질 특성별 강점과 약점을 보여 준다."
  - "역량 질문(CQ)에는 전제가 들어 있고, 이 전제를 검사하는 테스트가 Authoring Test다."
  - "Authoring Test는 질문이 의미 있게 성립하는지를 확인하며, 답이 맞는지는 확인하지 않는다."
---

## 모든 피자가 답으로 나오는 질문

피자 온톨로지(Ontology)를 만들고 "돼지고기가 들어가는 피자는?"이라고 물었더니 등록된 피자가 전부 나왔다고 해 보자. 오류가 난 것도 아니고 피자, 토핑, 둘을 잇는 관계(Relation)도 모두 정의되어 있다. 계층이 지나치게 깊거나 관계가 복잡하게 얽힌 곳도 없어서, 구조만 점검하면 별문제 없이 통과할 만하다.

반대로 어떤 피자도 나오지 않을 수 있다. 정말 그런 피자가 없는 건지, 온톨로지를 잘못 설계한 건지는 답만 봐서는 가리기 어렵다. 구조 점수를 더 꼼꼼히 매겨도 마찬가지라서, 답을 계산하기 전에 먼저 봐야 할 것이 따로 있다.

## OQuaRE의 구조 품질 점수

온톨로지 평가는 구조와 품질이 좋은지 묻는 평가와, 사용자의 질문에 의미 있게 답할 수 있는지 묻는 평가로 나눌 수 있다. 2011년에 나온 OQuaRE는 앞쪽에 해당한다. 온톨로지도 소프트웨어 산출물이라고 보고, 소프트웨어 품질 표준인 SQuaRE(ISO/IEC 25000)를 온톨로지에 맞게 바꿨다. 목적이 비슷한 온톨로지가 여러 개일 때 근거를 가지고 고르도록 돕는 것이 목표다.

평가 기준은 세 단계로 내려간다. 맨 위의 Characteristic은 유지보수성(Maintainability)처럼 평가하려는 품질 특성이고, Subcharacteristic은 이를 재사용성, 변경 용이성 등으로 나눈 하위 특성이다. 맨 아래의 Metric은 온톨로지 구조에서 직접 계산하는 값이다.

![OQuaRE의 일곱 가지 Characteristic과 각각의 의미, Subcharacteristic을 정리한 표](/assets/images/posts/ontology/s08-oquare-characteristics.jpg)

왼쪽 열이 점수를 받는 품질 특성이고, 오른쪽 열이 그 점수를 계산할 때 쓰는 하위 특성이다. 출처: [DSBA 세미나 8강](https://www.youtube.com/watch?v=w193fz0X1oE&t=392s)
{: .image-source}

점수는 반대로 아래에서 위로 올라간다. Metric마다 값의 범위가 달라서 먼저 1~5점으로 맞추는데, 1점은 수용 불가, 3점은 최소한으로 수용할 수 있는 수준, 5점은 요구사항을 넘어선 수준이다. 예를 들어 DITOnto는 최상위 범주(Class)인 Thing에서 가장 아래 범주까지 내려가는 가장 긴 경로의 길이다. 피자 온톨로지에서 이 값이 4라면 아래 표의 (2, 4] 구간에 들어가 4점이 된다.

![Metric 14개의 원래 값을 1점부터 5점까지의 구간으로 나눈 기준표](/assets/images/posts/ontology/s08-metric-score.jpg)

DITOnto 행은 값이 작을수록, RROnto부터 ANOnto까지의 행은 비율이 클수록 점수가 높다. 출처: [DSBA 세미나 8강](https://www.youtube.com/watch?v=w193fz0X1oE&t=582s)
{: .image-source}

이렇게 바꾼 점수를 관련 있는 것끼리 평균 내면 하위 특성 점수가 되고, 하위 특성 점수를 다시 평균 내면 품질 특성 점수가 된다. 저자들은 순위를 매기기보다 강점과 약점을 알려 주려고 만든 방법이라고 설명한다. 그래서 총점 하나보다 특성별 점수를 봐야 한다. 구조 점수는 높아도 이해하고 사용하는 데 드는 노력을 보는 Operability 점수는 낮을 수 있기 때문이다.

### 유지보수성 점수의 계산 예

유지보수성에 속하는 두 하위 특성을 직접 계산해 보면 평균이 무엇을 보여 주고 무엇을 가리는지 드러난다. Metric 값은 예시로 정했고, 점수는 위의 기준표로 바꿨다.

모듈성(Modularity)에는 Metric 두 개가 연결된다. 범주당 속성과 관계의 평균 수인 WMCOnto가 6이면 4점, 범주당 직접 부모의 평균 수인 CBOOnto가 1이면 5점이라 모듈성은 (4 + 5) ÷ 2 = 4.5점이다.
오류의 원인을 찾기 쉬운지 보는 분석 용이성(Analysability)은 Metric 여섯 개의 평균이다.

```text
Metric      값   점수      한 갈래를 9단계로 늘린 뒤
WMCOnto     6    4        4
DITOnto     4    4        1   (값 9)
RFCOnto     5    4        4
NOMOnto     3    4        4
LCOMOnto    3    4        4
CBOOnto     1    5        5
평균             4.2      3.7
```

계층 한 갈래만 9단계까지 깊어지면 가장 긴 경로를 재는 DITOnto는 1점, 즉 수용할 수 없는 수준으로 떨어진다. 나머지 Metric은 평균값이라 같은 점수 구간에 머문다고 가정했다. 그러면 분석 용이성은 4.2점에서 3.7점으로 내려갈 뿐이라 평균만 보면 여전히 무난해 보인다. 그래서 특성 점수가 괜찮아도 1점이나 2점을 받은 Metric이 있는지는 따로 확인해야 한다.
버전을 올릴 때마다 같은 Metric을 재서 앞 버전과 비교하면 이런 변화를 더 빨리 찾을 수 있다.

### 구조 점수로 알 수 없는 질문 적합성

점수 구간은 저자들이 제안한 값이고, 모든 항목을 같은 비중으로 평균 내도 되는지는 후속 과제로 남겨 두었다. 무엇보다 계층의 깊이와 관계의 수만으로는 돼지고기를 묻는 질문에 답할 수 있는지 알 수 없다. OQuaRE에도 목적 적합성을 보는 Functional adequacy가 있지만, 하위 특성은 검색과 질의, 지식 재사용 같은 일반적인 용도로 나뉜다. **내가 던질 질문을 받을 수 있는지는 그 질문을 기준으로 따로 확인해야 한다.**

## 역량 질문의 전제와 Authoring Test

온톨로지가 답할 수 있어야 하는 질문을 역량 질문(Competency Question, CQ)이라고 한다. "돼지고기가 들어가는 피자는?"도 CQ다. 도메인 전문가는 논리식으로 요구사항을 쓰기 어렵지만 질문은 평소 쓰는 말로 적을 수 있다. 이 질문 목록이 온톨로지의 기능 요구사항이 된다.

그런데 질문에는 말로 드러나지 않은 전제(Presupposition)가 들어 있다. "강아지 밥 주는 건 그만뒀어?"라는 질문은 상대가 강아지를 키우고 밥을 주고 있었다는 전제가 맞아야 성립한다. 돼지고기 질문도 마찬가지다. 2014년에 나온 CQOA(Competency Question-driven Ontology Authoring) 논문은 이런 전제를 하나씩 꺼내 검사할 수 있는 형태로 바꾸고, 이를 Authoring Test라고 부른다.

![돼지고기가 들어가는 피자를 묻는 질문에서 다섯 가지 전제를 꺼내 각각 Authoring Test로 바꾼 그림](/assets/images/posts/ontology/s08-authoring-test.jpg)

위의 세 전제는 용어가 있는지를, 아래 두 전제는 돼지고기가 든 피자와 들지 않은 피자가 모두 존재할 수 있는지를 검사한다. 출처: [DSBA 세미나 8강](https://www.youtube.com/watch?v=w193fz0X1oE&t=1144s)
{: .image-source}

그림의 satisfiable은 그 조건에 맞는 개체(Instance)가 존재할 수 있다는 뜻이고, 추론기(Reasoner)가 자동으로 판정한다. 처음에 본 두 상황은 마지막 두 전제에서 걸린다. 모든 피자에 돼지고기 토핑이 필수라고 정의했다면 돼지고기가 없는 피자는 존재할 수 없어서 피자 전체가 답이 된다. 반대로 돼지고기 토핑을 아예 가질 수 없게 정의했다면 답은 언제나 '없음'이다. 어느 쪽이든 질문으로 피자를 구분할 수 없으니 설계를 다시 봐야 한다.

### owlready2로 실행한 Authoring Test

그림의 다섯 전제는 Python 라이브러리 `owlready2`로 검사할 수 있다. 용어가 있는지는 이름으로 찾아보고, 존재할 수 있는지는 전제를 범주로 정의한 다음 추론기에 맡긴다.

```python
from owlready2 import *

onto = get_ontology("http://example.org/pizza.owl")
with onto:
    class Pizza(Thing): pass
    class Topping(Thing): pass
    class PorkTopping(Topping): pass
    class hasTopping(ObjectProperty):
        domain = [Pizza]
        range = [Topping]

    # 잘못된 설계: 모든 피자에 돼지고기 토핑을 필수로 건다
    # Pizza.is_a.append(hasTopping.some(PorkTopping))

# 위의 세 전제: 용어가 있는가
for name in ["Pizza", "PorkTopping", "hasTopping"]:
    print("PASS" if onto[name] else "FAIL", name)

# 아래의 두 전제: 그런 피자가 존재할 수 있는가
with onto:
    class PizzaWithPork(Thing):
        equivalent_to = [Pizza & hasTopping.some(PorkTopping)]
    class PizzaWithoutPork(Thing):
        equivalent_to = [Pizza & hasTopping.only(Not(PorkTopping))]

sync_reasoner()   # HermiT 추론기를 실행한다. Java가 필요하다
impossible = set(default_world.inconsistent_classes())
for cls in [PizzaWithPork, PizzaWithoutPork]:
    print("FAIL" if cls in impossible else "PASS", cls.name)
```

이대로 실행하면 다섯 줄이 모두 PASS로 나온다. 주석으로 막아 둔 줄을 풀면 `PizzaWithoutPork`가 FAIL로 바뀐다. 이때 토핑을 하나도 적지 않은 마르게리타를 등록해도 추론기는 `PizzaWithPork`로 분류하는데, 처음에 본 "등록된 피자가 전부 답으로 나오는" 상황이 바로 이것이다.
반대로 `some(PorkTopping)` 대신 `only(Not(PorkTopping))`을 걸면 `PizzaWithPork`가 FAIL이 된다. 답이 언제나 비는 쪽이다.

두 경우 모두 온톨로지 자체에는 모순이 없어서 추론기가 오류를 내지 않는다. 그래서 CQ의 전제를 범주로 만들어 추론기에 물어봐야 드러난다. 이 스크립트를 온톨로지를 고칠 때마다 CI에서 돌리면, 나중에 추가한 제약이 기존 질문을 망가뜨렸는지도 확인할 수 있다.

### 테스트로 확인하지 못하는 정답

테스트를 통과했다고 답까지 맞는 것은 아니다. 검사하는 것은 그런 피자가 존재할 수 있는지까지다. 실제 피자 데이터가 비어 있거나 페퍼로니 피자에 토핑을 잘못 연결해 두었다면, 테스트를 모두 통과하고도 답이 비거나 틀릴 수 있다. **Authoring Test는 온톨로지가 질문을 의미 있게 받을 준비가 되었는지를 확인한다.**

답이 맞는지까지 보려면 같은 CQ에 기대하는 답을 붙여 둔다. 예를 들어 돼지고기가 든 피자 두 개와 들지 않은 피자 한 개를 시험용 데이터로 넣고, 질의 결과가 정확히 그 두 개인지 비교한다. 전제 검사는 통과했는데 이 비교에서 어긋나면 설계보다 데이터나 질의문을 먼저 의심할 수 있다.

## 비교 질문에 추가되는 전제

질문이 조금만 달라져도 전제가 늘어난다. "가장 싼 피자는?"에 답하려면 피자와 가격을 잇는 속성(Property)이 있어야 하고, 그 값이 정수나 실수처럼 크기를 비교할 수 있는 자료형이어야 한다. 피자마다 다른 가격을 가질 수도 있어야 한다. 모든 피자의 가격이 같도록 정의되어 있으면 '가장 싼'이라는 말이 피자를 가려내지 못한다.

"토핑이 가장 많은 피자는?"은 값 대신 관계의 개수를 비교한다. 이때는 피자마다 토핑 수가 다를 수 있어야 한다. 온톨로지를 만들기 전에 이런 질문을 적어 두면 가격을 어떤 자료형으로 둘지, 토핑 수를 고정해도 되는지를 설계하면서 정할 수 있다.

CQOA 논문은 실제 질문 145개를 분석해 이런 형태를 12가지로 정리했다. 저자들은 형태마다 필요한 전제가 정해지므로, 정해진 형식으로 질문을 쓰면 테스트를 자동으로 만들 수 있다고 설명한다.

## CQ 테스트와 OQuaRE의 적용 시점

질문을 먼저 쓰고 테스트를 만든 다음 온톨로지를 고쳐 나가는 흐름을 보면서 TDD(Test-Driven Development)와 비슷한 것 같다고 생각했다. CQOA 논문도 구현 전에 테스트를 먼저 쓰는 소프트웨어 개발 방식에서 아이디어를 가져왔다고 밝힌다. 다만 TDD의 테스트가 보통 코드의 실행 결과를 확인한다면, 여기서는 답을 계산하기 전에 질문이 성립하는지를 확인한다.

![가운데 피자 온톨로지를 두고 왼쪽에는 구축 후에 하는 OQuaRE 평가를, 오른쪽에는 구축과 함께 하는 CQ 기반 평가를 비교한 그림](/assets/images/posts/ontology/s08-two-evaluations.jpg)

CQ 기반 평가(오른쪽)는 질문과 온톨로지를 함께 입력받아 통과 여부를 내고, OQuaRE(왼쪽)는 온톨로지만 받아 특성별 점수를 낸다. 출처: [DSBA 세미나 8강](https://www.youtube.com/watch?v=w193fz0X1oE&t=1602s)
{: .image-source}

그래서 개인적으로는 CQ를 온톨로지를 구축할 때 루브릭으로 쓰고, 온톨로지가 완성되면 OQuaRE로 평가할 수 있다고 생각한다. 세미나에서도 CQ 기반 평가는 구축과 함께, OQuaRE는 구축한 뒤에 하는 것으로 나눈다. 테스트가 실패하면 빠진 범주나 잘못 건 제약을 그 자리에서 고치고, 완성된 뒤에는 유지보수나 재사용 면에서 어디가 약한지 보는 식이다.

다만 이렇게 테스트를 먼저 쓰면 온톨로지를 만드는 효율과 생산성이 실제로 높아지는지는 논문에서 실험하지 않고 후속 과제로 남겼다.

## 마무리

모든 피자가 답으로 나왔다면 계층 깊이를 재기 전에 그 질문의 전제부터 확인하는 편이 빠르다. 돼지고기가 없는 피자가 존재할 수 없게 정의된 온톨로지는 구조 점수가 높아도 그 질문에는 쓸모가 없다.

온톨로지를 새로 만든다면 꼭 답해야 하는 질문 몇 개를 먼저 적고, 이미 있는 온톨로지 중에서 고르거나 오래 관리해야 한다면 특성별 점수를 함께 보면 된다. 어느 쪽이든 결과가 좋아도 답이 맞는지는 실제 데이터로 따로 확인해야 한다.

# Reference

- [[DSBA Study] Ontology & Knowledge Graph 2주차 S08. 온톨로지 평가 방법론](https://www.youtube.com/watch?v=w193fz0X1oE)
- [Duque-Ramos et al. (2011), OQuaRE: A SQuaRE-based Approach for Evaluating the Quality of Ontologies](https://50years.acs.org.au/content/dam/acs/50years/journals/jrpit/JRPIT43.2.159.pdf)
- [Ren et al. (2014), Towards Competency Question-Driven Ontology Authoring](https://doi.org/10.1007/978-3-319-07443-6_50)
