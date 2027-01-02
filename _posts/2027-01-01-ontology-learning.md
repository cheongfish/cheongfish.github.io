---
title: "[Ontology] 텍스트 기반 온톨로지 학습"
date: 2027-01-01 20:31:07 +0900
categories: [onto-build, study]
tags: [ontology, ontology-learning, layer-cake, term-extraction, relation-extraction]
excerpt: "문서에서 용어와 관계를 자동으로 뽑을 때 후보를 모으고 고르는 방법, 그리고 채점이 어려운 이유"
summary:
  - "Layer Cake는 온톨로지 학습을 용어, 동의어, 개념, 계층, 관계, 규칙의 여섯 층으로 나눈다."
  - "용어와 관계는 다른 층이지만, 언어적 단서로 후보를 넓게 모으고 통계로 골라낸다는 구조는 같다."
  - "P-Mod는 구성 단어를 바꾸기 어려운 정도로 용어를 고르고, 웹 기반 방법은 검색 결과 수로 관련 있는 개념을 고른다."
  - "비분류 관계는 대조할 정답이 거의 없어서 평가 결과가 대신 쓴 기준의 범위에 묶인다."
---

## 전문 용어보다 다섯 배 넘게 자주 나온 일반 표현

의학 논문 초록을 1억 400만 단어 모아 놓고 세 단어짜리 표현의 빈도를 세면 `t cell response`는 2,410번, `long terminal repeat`는 434번 나온다. 많이 나온 쪽이 전문 용어일 것 같지만 의학 용어 체계에 등재된 것은 434번 나온 쪽이다. 빈도순으로 용어를 뽑으면 정작 필요한 말이 뒤로 밀린다.

특정 분야의 개념과 관계를 정의한 온톨로지(Ontology)를 사람이 손으로 만들면 시간과 비용이 많이 들고, 새 용어가 계속 생기는 분야에서는 금세 뒤처진다. 그래서 텍스트에서 개념과 관계를 자동이나 반자동으로 뽑는 온톨로지 학습(Ontology Learning)이 연구되었다.

용어는 그래도 사전과 대조해 볼 수 있다. 관계로 올라가면 고혈압과 동맥경화를 제대로 이어 놓고도 채점에서는 관련이 낮다는 점수를 받는 일이 생긴다.

## Layer Cake로 나눈 온톨로지 학습 단계

문서에서 온톨로지를 뽑는 일은 단어를 찾는 것부터 추론 규칙을 세우는 것까지 성격이 다른 작업이 섞여 있다. Layer Cake는 이 일을 여섯 층으로 나눈 모델로, 각 층이 바로 아래층의 결과를 입력으로 받는다.

![용어, 동의어, 개념, 계층, 관계, 규칙이 아래에서 위로 쌓인 Layer Cake 그림과 폐암을 예로 든 층별 작업 표](/assets/images/posts/ontology/s07-layer-cake.jpg)

표는 맨 아래 Terms부터 위로 읽는다. 문서에서 뽑은 '폐암'이라는 말이 개념이 되고, 다른 개념과 이어진 뒤 규칙에 쓰인다. 출처: [DSBA 세미나 7강](https://www.youtube.com/watch?v=olowD5Jyi1I&t=310s)
{: .image-source}

아래 세 층은 말을 개념으로 바꾸는 과정이다. 문서에서 '폐암'과 'lung cancer'를 각각 용어로 뽑고, 둘이 같은 뜻이라고 묶은 다음, 하나의 범주(Class)로 정의한다. 나머지 세 층은 그 개념을 잇는다. '폐암은 암이다'는 계층이고 '흡연이 폐암을 유발한다'는 관계(Relation)이며, 여기서 '흡연자는 폐암 위험군이다'를 끌어내는 것이 규칙이다.

위로 갈수록 추상적이고 자동화하기 어렵다. 특히 계층과 관계 사이에서 난도가 크게 달라진다. 계층은 관계의 종류가 is-a 하나로 정해져 있어 어떤 개념끼리 이을지만 고르면 된다. 반면 관계 층에서 다루는 비분류 관계(Non-taxonomic Relation)는 유발, 치료, 목적처럼 종류가 정해져 있지 않아서 이을 개념과 관계의 이름을 함께 찾아야 한다.

그래서 어떤 도구가 몇 층까지 뽑아 주는지가 도구를 비교하는 기준이 된다. **아래층이 부실하면 위층도 함께 흔들린다.** 용어 층에서 `long terminal repeat`를 놓쳤다면 위층에서 아무리 관계를 잘 찾아도 이 용어는 온톨로지에 들어오지 못한다.

## 언어적 후보 추출과 통계적 선별

세미나에서 다룬 두 논문은 각각 용어 층과 관계 층을 맡지만 일을 나누는 방식이 같다. 먼저 품사나 구문 같은 언어적 단서로 후보를 넉넉하게 모아 놓치는 것을 줄이고(recall), 그다음 통계 지표로 걸러 남은 것의 정확도를 높인다(precision).

![용어 층 논문은 명사구를 P-Mod로 고르고, 관계 층 논문은 동사구 패턴을 웹 통계로 고른다고 비교한 표](/assets/images/posts/ontology/s07-candidate-selection.jpg)

두 논문은 푸는 문제와 데이터가 다르지만, ① 언어적 후보와 ② 통계적 방법이라는 두 행은 똑같이 있다. 출처: [DSBA 세미나 7강](https://www.youtube.com/watch?v=olowD5Jyi1I&t=574s)
{: .image-source}

### Terms 층의 명사구와 P-Mod

의학 용어는 대부분 여러 단어로 된 명사구라서 2~4단어짜리 명사구를 모두 후보로 모은다. 이 단계에서는 `t cell response`도 `long terminal repeat`도 똑같이 후보다.

고를 때는 빈도 대신 단어를 바꾸기 어려운 정도를 본다. 전문 용어는 굳어진 표현이라 한 단어만 바꿔도 잘 쓰이지 않는 말이 된다는 직관인데, 이 정도를 수치로 만든 지표가 P-Mod(Paradigmatic Modifiability)다. `long terminal ___`의 빈칸에 어떤 단어든 들어간 경우는 모두 436번이고, 그중 434번이 repeat였다. `t cell ___`는 27,424번 나오는데 response는 2,410번으로 9%쯤이니, 나머지 91%에는 다른 단어가 들어간 셈이다.

![long terminal repeat와 t cell response의 빈칸별 빈도와 고정도를 계산한 표, 그리고 두 표현의 t-test와 P-Mod 순위 비교](/assets/images/posts/ontology/s07-p-mod-result.jpg)

위쪽 표의 `long terminal k3`과 `t cell k3` 행이 본문에서 계산한 빈칸이다. 아래 표에서는 두 표현의 순위가 뒤집힌다. 출처: [DSBA 세미나 7강](https://www.youtube.com/watch?v=olowD5Jyi1I&t=1276s)
{: .image-source}

이 비율을 빈칸의 위치와 개수를 바꿔 가며 구해 모두 곱하면 P-Mod가 된다. 위쪽 표의 빈도를 그대로 넣고, 빈칸이 하나인 경우와 둘인 경우를 세 가지씩 곱해 보자.

```python
from math import prod

def p_mod(freq, one_blank, two_blanks):
    return prod(freq / f for f in one_blank + two_blanks)

term = p_mod(434, [460, 448, 436], [1831, 1062, 1371])
non_term = p_mod(2410, [3248, 2665, 27424], [40143, 120056, 34925])
print(f"long terminal repeat: {term:.7f}")
print(f"t cell response:      {non_term:.7f}")
```

```text
long terminal repeat: 0.0278975
t cell response:      0.0000049
```

빈도는 `t cell response`가 다섯 배 넘게 높은데, P-Mod는 `long terminal repeat`가 5,000배 넘게 높다. 비율을 곱하기 때문에 한 자리라도 다른 단어가 자주 들어가면 점수가 크게 떨어진다. 슬라이드와 논문의 표에는 `t cell response`의 값이 0.00005로 적혀 있지만, 같은 표의 빈도로 계산하면 0.000005에 가깝다. 어느 값을 쓰든 두 표현의 순서는 같다.

논문이 순위를 매길 때는 세 칸을 모두 비운 경우까지 곱한다. 이때 분모는 세 단어 후보 전체의 빈도라서 모든 후보에 똑같고, 결국 표현의 빈도가 점수에 조금 반영된다. 빈도의 영향을 크게 받는 t-test에서 242위였던 `long terminal repeat`는 P-Mod로 24위가 되고, 24위였던 `t cell response`는 1,249위로 내려간다.

물론 이 기준도 놓치는 용어가 있다. `bone marrow cell`은 실제 용어지만 cell이 다른 표현에도 흔히 들어가는 단어라서 t-test 31위에서 P-Mod 550위로 밀린다. 표현의 길이에 따라서도 결과가 다르다. 상위 1%에서 실제 용어의 비율을 보면 세 단어 표현은 P-Mod가 62%로 t-test의 55%를 앞서지만, 네 단어 표현은 43%로 t-test의 50%에 뒤진다. 한 단어로 된 용어는 함께 굳어진 단어가 없어 이 방법으로 고를 수 없다.

### Relations 층의 동사구와 웹 검색 수

관계 층에서는 동사구가 단서가 된다. '무엇이 무엇을 유발한다'처럼 비분류 관계는 동사로 표현되는 경우가 많으니, 동사구를 그대로 관계의 이름으로 쓰는 것이다.

고혈압(hypertension)에서 출발하면 이 단어 앞뒤에 나온 동사구부터 모은다. 그중 `is associated with`나 `is treated with`처럼 고혈압과 유독 자주 붙어 나오는 것을 남기고, `believe in` 같은 일반 동사는 버린다. 남은 동사구로 `"___ is associated with hypertension"`을 검색하면 빈칸에 들어갈 개념 후보가 모인다.

후보를 고르는 통계는 검색 결과 수다. 후보 개념이 나온 문서 중에서 고혈압도 함께 나온 문서의 비율을 계산해, 기준값을 넘는 개념만 온톨로지에 넣는다.

![고혈압과 연결된 개념을 동사구와 관련도 점수로 정리한 표로, 위쪽에는 high sodium diet와 atherosclerosis가 있고 아래쪽에는 unit과 some problem이 있다](/assets/images/posts/ontology/s07-hypertension-relations.jpg)

가운데 열의 동사구가 관계 이름이고, 맨 오른쪽이 고혈압과 함께 나온 비율이다. 아래쪽 기울임꼴 행은 점수가 0.01에도 못 미친다. 출처: [DSBA 세미나 7강](https://www.youtube.com/watch?v=olowD5Jyi1I&t=2498s)
{: .image-source}

high sodium diet는 0.512로, 이 말이 나온 문서의 절반 정도에 고혈압도 나온다. 반면 some problem은 0.002에 그친다. '고혈압은 어떤 문제 때문에 생긴다'는 말이 되는 문장이지만 온톨로지에 넣을 정보는 없으니 걸러지는 편이 맞다. 다만 이 점수는 두 개념이 한 문서에 같이 나오는지만 세고 그 사이의 동사는 보지 않는다.

## 정답이 없는 비분류 관계의 평가

용어를 고른 결과는 채점하기가 비교적 쉽다. P-Mod 논문은 전문가에게 하나하나 묻는 대신, 여러 의학 용어 체계를 통합한 UMLS에 등재되어 있으면 용어로 인정했다. 앞에서 `long terminal repeat`를 용어라고 부른 근거도 여기에 있다.

비분류 관계에는 이런 답안지가 거의 없고, 뽑힌 관계가 많아 사람이 일일이 보기도 어렵다. 그래서 관계 층 논문은 영어 어휘 데이터베이스인 WordNet을 빌려 왔다. 두 개념의 정의문이 얼마나 비슷한지 점수를 매기고, 논문의 방법이 고른 결과와 맞는지 대조했다.

고혈압 분야에서는 선택한 144개 중 76개만 WordNet 기준으로도 맞았다. 절반을 조금 넘는 수치인데, 틀린 쪽이 꼭 추출 방법이라고 하기는 어렵다. 동맥경화와 고혈압은 의학적으로 밀접하지만 WordNet의 동맥경화 정의문에는 고혈압이 나오지 않아서 0.04점을 받았다. 센서 분야는 개념의 60%가 WordNet에 아예 없어 채점조차 하지 못했다. 논문도 낮은 성능의 원인을 WordNet에서 찾는다.

관계의 이름은 아예 채점 대상에서 빠졌다. 정의문 비교로는 개념 쌍이 관련 있는지만 알 수 있어서, 동사구로 붙인 이름이 맞는지는 평가하지 못했다. 앞의 고혈압 표에는 짠 식단이 고혈압과 '관련 있다'는 행과 고혈압이 과도한 소금 섭취로 '생긴다'는 행이 함께 있는데, 어느 이름이 더 정확한지는 점수로 알 수 없다. **대신 쓴 정답으로 채점한 결과는 그 정답이 담고 있는 범위까지만 믿을 수 있다.**

## 도메인 전문가가 없을 때 남는 검증 문제

온톨로지 학습도 사람을 완전히 빼려는 시도는 아니다. 기계가 대량의 문서에서 후보를 뽑으면 전문가가 검토하고 보완하는 구조에 가깝다. 두 표현의 뜻이 같은지, 어느 수준까지 추상화할지 정하는 일에는 여전히 사람의 판단이 필요하기 때문이다.

나도 강의를 들으면서 검증 문항을 만드는 일과 그 결과가 맞는지 판단할 도메인 전문가가 함께 있어야 완성도 높은 온톨로지가 나올 것 같다고 생각했다. 그런데 전문가가 참여할 수 없는 경우에는 어떻게 해야 할지 의문이 남았다.

당장 떠오른 방법은 두 가지다. 하나는 LLM의 도움이라도 받는 것이고, 다른 하나는 온톨로지를 만드는 개발자가 사전에 도메인 데이터를 파악하는 시간을 충분히 갖는 것이다. 다만 두 방법이 실제로 유효한지는 아직 판단하지 못했다. WordNet의 사례를 생각하면, 전문가 대신 무엇을 기준으로 삼든 그 기준이 모르는 영역이 어디인지는 따로 확인해야 한다.

전문가의 시간을 조금이라도 얻을 수 있다면 볼 순서는 정할 수 있다. 고혈압 분야라면 선택한 144개 중 WordNet과 어긋난 68개를 먼저 보여 주고, 맞았다고 나온 76개에서는 일부만 무작위로 뽑아 확인하는 식이다. 앞쪽에서는 동맥경화처럼 기준이 놓친 관계를 건지고, 뒤쪽에서는 기준이 잘못 통과시킨 관계가 얼마나 되는지 가늠한다. 이때 관계의 이름도 함께 물어보면 WordNet으로 채점하지 못한 부분까지 확인된다.

## 마무리

`long terminal repeat`를 찾아낸 것은 몇 번 나왔는지보다 다른 단어로 바꿀 수 있는지를 물었기 때문이다. 후보를 넓게 모으는 단계와 고르는 단계가 나뉘어 있으면 이렇게 고르는 기준만 바꿔 볼 수 있고, 관계 층에서도 같은 구조를 쓸 수 있다.

하지만 고혈압과 동맥경화처럼 잘 이어 놓은 관계도 채점 기준에 없으면 낮은 점수를 받는다. 자동 추출 결과의 점수를 볼 때는 무엇을 정답으로 삼았는지, 그리고 개념 쌍만 채점했는지 관계의 이름까지 채점했는지를 먼저 확인하는 편이 좋다.

# Reference

- [[DSBA Study] Ontology & Knowledge Graph 1주차 S03. 전통 구축 방법론 ② — 텍스트 기반 온톨로지 자동 추출 — 방법론 & 도구](https://www.youtube.com/watch?v=5SGJHBcOCWU)
- [[DSBA Study] Ontology & Knowledge Graph 2주차 S07. 텍스트 기반 온톨로지 자동 추출 방법론](https://www.youtube.com/watch?v=olowD5Jyi1I)
- [Konys (2019), Knowledge Repository of Ontology Learning Tools from Text](https://doi.org/10.1016/j.procs.2019.09.332)
- [Wermter, Hahn (2005), Finding New Terminology in Very Large Corpora](https://doi.org/10.1145/1088622.1088648)
- [Wermter, Hahn (2005), Paradigmatic Modifiability Statistics for the Extraction of Complex Multi-Word Terms](https://aclanthology.org/H05-1106/)
- [Sánchez, Moreno (2008), Learning non-taxonomic relationships from web documents for domain ontology construction](https://doi.org/10.1016/j.datak.2007.10.001)
