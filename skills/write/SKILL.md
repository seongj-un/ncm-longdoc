---
name: write
description: 긴 문서(보고서, 설계 문서, 가이드, 제안서, 백서 등 대략 1,500자 이상)를 써 달라는 요청에 씁니다. 계획을 먼저 세우고 섹션별 요지와 본문을 서브에이전트로 병렬 작성한 뒤 일관성을 검수합니다. 짧은 글(1,500자 미만 예상), 수정·교정·요약·번역, 코드 작성에는 쓰지 않습니다.
argument-hint: "<요청> [출력 파일] [levels 2|3|4] [fast] [review-plan] [분량] [독자] [문체]"
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/ncm.sh *)
---

# 긴 문서 쓰기 (ncm-longdoc)

NCM의 거친 개념에서 세부로 내려가는 병렬 생성 방식을 서브에이전트로 옮긴 절차입니다. 같은 단계의 섹션은 앞 단계 결과만 보고 동시에 씁니다. 중간 결과는 모두 `.ncm/<run-id>/` 파일에 둡니다. 본문 전체를 당신(메인 세션)의 컨텍스트로 옮기지 않습니다.

요청: $ARGUMENTS

`SCRIPT` = `${CLAUDE_PLUGIN_ROOT}/scripts/ncm.sh` (항상 이 절대 경로 그대로, Bash 호출 하나에 명령 하나씩. `cd`, `&&`, `;`, `$(...)`로 묶으면 권한 확인이 뜹니다.)
`STYLE` = `<RUN>/style.md` (init이 플러그인의 문체 지침을 실행 폴더로 복사해 둡니다. 플러그인 폴더는 서브에이전트가 읽지 못할 수 있습니다.)

## 0. 인자 읽기
요청 문장에서 다음을 알아듣습니다. 없으면 기본값입니다.
- 출력 파일: 기본 `./<제목-슬러그>.md`(L1 뒤에 정함)
- `levels` 2|3|4: 기본 3. 2는 요지 단계 생략(짧은 문서, 속도 우선). 4는 본문 개요 뒤 문단을 병렬로 채움(대략 3만 자 이상의 정말 긴 문서에만).
- `fast`: 검수 단계 생략
- `review-plan`: L1 계획을 사용자에게 보여 주고 한 번 확인받은 뒤 진행. 기본은 묻지 않고 진행
- 분량, 독자, 문체, 사용자가 준 자료(파일 경로, 붙여 넣은 메모)
- 이어서 하기: 사용자가 기존 run-id(`.ncm/` 아래 폴더)를 말하면 그 폴더로 재개

예상 분량이 1,500자 미만이면 이 절차를 쓰지 말고 바로 쓰고 끝냅니다.

## 1. L1 계획 (당신이 직접, 1회)
`SCRIPT init --levels <N> [run-id]` 가 실행 폴더 경로(`.ncm/<run-id>`)를 출력합니다. 이후 이 값을 `RUN`(절대 경로로 바꿔서)이라 부릅니다. `SCRIPT mark <RUN> L1 start`.
`<RUN>/plan.md`를 `<RUN>/plan-format.md`(Read로 읽음) 형식으로 씁니다. 품질의 대부분이 여기서 정해집니다. 대화 맥락과 사용자 자료를 반영하고, 섹션은 3~15개, 섹션마다 "다루지 않을 것"을 적어 이웃과의 겹침을 막습니다. 섹션 제목 줄 `### s01 | 제목` 형식은 스크립트가 읽으므로 지킵니다. 이미 `plan.md`가 있는 run-id면 다시 쓰지 않습니다.
`SCRIPT mark $RUN L1 end`. `review-plan`이면 계획을 보여 주고 확인받습니다.

## 2. 병렬 단계 공통 규칙
- 섹션 id 목록은 `SCRIPT ids $RUN`, 아직 결과가 없는 것은 `SCRIPT missing $RUN <L2|L3|L4>`. 있는 파일은 다시 만들지 않습니다.
- 한 단계의 서브에이전트는 **한 메시지 안에서 한꺼번에** 호출합니다(한 번에 20개가 상한이니 넘으면 20개씩 묶어 순서대로). 호출 하나가 끝나길 기다렸다가 다음 것을 부르지 않습니다.
- 각 호출 프롬프트는 `키=값` 줄만 담습니다: `RUN`(절대 경로), `ID`, `STYLE`(절대 경로), `MATERIALS`(그 섹션에 필요한 자료 경로와 범위만. 없으면 `none`), 필요하면 `MODE`. 계획이나 요지를 프롬프트에 복사하지 않습니다. 작업자가 파일에서 읽습니다.
- 작업자는 한 줄 영수증(`<id> ok ...`)만 돌려줍니다. 모든 작업자가 끝날 때까지 기다린 뒤에 다음 단계로 갑니다.
- 단계가 끝나면 `SCRIPT missing $RUN <단계>`를 봅니다. 비어 있지 않으면 그 항목만 한 번 다시 부릅니다. 그래도 비면 포기하고 넘어갑니다(조립 스크립트가 요지를 본문 자리에 넣고 `<!-- ncm: 생성 실패 -->`를 붙입니다).
- 단계 앞뒤로 `SCRIPT mark $RUN <단계> start`, `... end <그 단계에서 부른 서브에이전트 수>`.

## 3. L2 요지 (`levels 2`면 건너뜀)
모든 섹션에 대해 에이전트 `ncm-longdoc:section-gist`를 한꺼번에 부릅니다. 결과는 `$RUN/L2/<id>.md`.

## 4. L3 본문
모든 섹션에 대해 에이전트 `ncm-longdoc:section-writer`를 한꺼번에 부릅니다(`MODE=section`, `levels 4`면 `MODE=outline`). 결과는 `$RUN/L3/<id>.md`. 같은 단계의 다른 섹션 본문은 작업자에게 보이지 않습니다.
- `levels 4`: 개요가 끝나면 `$RUN/L3/*.md`의 `- pNN:` 줄이 문단 목록입니다. `SCRIPT missing $RUN L4`가 돌려주는 `<id>-<pNN>` 항목마다 `section-writer`(`MODE=paragraph`, `PARAGRAPH=pNN`)를 한꺼번에 부릅니다. 결과는 `$RUN/L4/<id>-<pNN>.md`.

## 5. 조립과 검수
1. `SCRIPT assemble $RUN $RUN/draft.md` (plan 순서대로 이어 붙임. 본문을 직접 읽어 옮기지 않습니다.)
2. `fast`면 `SCRIPT assemble $RUN <출력 파일>`로 끝내고 6단계로.
3. 아니면 `SCRIPT mark $RUN review start` 뒤 에이전트 `ncm-longdoc:consistency-reviewer` 하나를 부릅니다(`RUN`, `DRAFT=$RUN/draft.md`, `STYLE`). 결과는 `$RUN/review.json`(`{"issues":[{"section","kind","fix"}]}`).
4. `review.json`을 읽습니다. 지적이 있으면 **지적받은 섹션만** `section-writer`(`MODE=revise`, `ISSUES=<그 섹션의 fix들>`)로 한꺼번에 다시 고칩니다. 전체를 다시 쓰지 않습니다. 고친 섹션 수는 `SCRIPT fixed $RUN <수>`로 남깁니다. `levels 4`에서도 같은 호출입니다(작업자가 그 섹션의 문단 파일 중 지적과 관련된 것만 덮어씁니다).
5. `SCRIPT mark $RUN review end <리뷰어 1 + 고친 섹션 수>`, 그다음 `SCRIPT assemble $RUN <출력 파일>`.

## 6. 마무리
`SCRIPT summary $RUN <출력 파일>` 이 돌려주는 한 줄을 사용자의 언어로 알립니다(섹션 수, 단계별 시간, 서브에이전트 호출 수, 실패 항목, 검수에서 고친 섹션 수, 출력 파일). 본문을 대화에 다시 붙여 넣지 않습니다. 실패 항목이 있으면 어느 섹션인지 말하고 같은 run-id로 다시 부르면 그 부분만 다시 시도한다고 알립니다.
