// mermaid 클라이언트 사이드 렌더링
// Kramdown+Rouge 가 만든 ```mermaid 코드블록(<div class="language-mermaid">)에서
// 원본 텍스트만 뽑아 <pre class="mermaid"> 로 바꾼 뒤, 블로그 하늘색 팔레트로 렌더한다.
// 이 파일은 mermaid 블록이 있는 글에서만 조건부로 로드된다(_includes/scripts.html).
import mermaid from "https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.esm.min.mjs";

// assets/css/main.scss 상단의 색과 맞춘다.
const SKY = {
  sky: "#d6ecfa", // $sky-color
  border: "#bcdcf2", // $border-color
  accent: "#1d8fd1", // $accent-color
  node: "#eaf5fd", // $sky-color 를 흰색과 반씩 섞은 값 (요약 박스와 같은 톤)
  cluster: "#f7fbfe",
  text: "#313131",
  white: "#ffffff",
};

// 사이트 본문과 동일한 폰트 스택을 '명시'한다($sans-serif).
// fontFamily: "inherit" 로 두면 mermaid 가 라벨 폭을 측정할 때의 폰트와
// 실제 렌더 폰트가 어긋나 라벨 박스가 ~1글자만큼 좁게 잡혀 글자가 잘린다.
// 측정·렌더 폰트를 같은 구체 스택으로 고정해 폭 계산을 일치시킨다.
const FONT_STACK =
  '"Pretendard Variable",Pretendard,-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif';

// Rouge 가 만든 코드블록 → mermaid 가 읽는 <pre class="mermaid"> 로 교체.
// textContent 로 읽으면 Rouge 의 <span> 분할과 HTML 엔티티(--&gt;&gt; 등)가
// 자동으로 디코드된 원본 다이어그램 텍스트를 얻는다.
const blocks = document.querySelectorAll(".language-mermaid");
blocks.forEach((block) => {
  const code = block.textContent.trim();
  const pre = document.createElement("pre");
  pre.className = "mermaid";
  pre.textContent = code;
  block.replaceWith(pre);
});

if (document.querySelector("pre.mermaid")) {
  // 설정을 먼저 한다. 기다리는 사이 load 이벤트가 오면 mermaid 가 기본 테마로 자동 실행되기 때문이다.
  mermaid.initialize({
    startOnLoad: false,
    // 기본값은 시각(ms)으로 id 를 만들어 도표끼리 id 가 겹치면 한 자리에 포개진다. 순번으로 만든다.
    deterministicIds: true,
    theme: "base",
    fontFamily: FONT_STACK,
    // 화면 폭에 맞춰 줄이지 않고 원래 크기로 그린다. 넓은 도표는 CSS 에서 가로 스크롤.
    flowchart: { useMaxWidth: false, curve: "basis" },
    sequence: { useMaxWidth: false },
    themeVariables: {
      fontFamily: FONT_STACK,
      fontSize: "14px",
      background: SKY.white,
      primaryColor: SKY.node,
      primaryBorderColor: SKY.accent,
      primaryTextColor: SKY.text,
      secondaryColor: SKY.white,
      tertiaryColor: SKY.cluster,
      lineColor: SKY.accent,
      textColor: SKY.text,
      edgeLabelBackground: SKY.white,
      // flowchart 노드
      nodeBorder: SKY.accent,
      clusterBkg: SKY.cluster,
      clusterBorder: SKY.border,
      // sequenceDiagram
      actorBkg: SKY.node,
      actorBorder: SKY.accent,
      actorTextColor: SKY.text,
      signalColor: SKY.accent,
      signalTextColor: SKY.text,
      labelBoxBkgColor: SKY.node,
      labelBoxBorderColor: SKY.accent,
      labelTextColor: SKY.text,
      noteBkgColor: SKY.sky,
      noteBorderColor: SKY.border,
      noteTextColor: SKY.text,
    },
  });
  // Pretendard 웹폰트가 늦게 오면 라벨 폭이 대체 글꼴로 측정되어 잘린다. 다 받은 뒤 그린다.
  await document.fonts.ready;
  await mermaid.run({ querySelector: "pre.mermaid" });
}
