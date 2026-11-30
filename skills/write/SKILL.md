---
name: write
description: 긴 문서(보고서, 설계 문서, 가이드, 제안서, 백서 등 대략 1만 5천 자 이상)를 써 달라는 요청에 씁니다. 분량에 따라 직접 쓰기 또는 계획, 섹션별 요지와 본문을 서브에이전트로 병렬 작성하는 절차를 고릅니다. 1만 5천 자 미만이면 병렬 절차 없이 한 번에 씁니다. 수정, 교정, 요약, 번역, 코드 작성에는 쓰지 않습니다.
argument-hint: "<요청> [출력 파일] [분량] [독자] [문체] [levels 2|3|4] [fast|review] [parallel] [review-plan] [notes-appendix]"
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/ncm.sh *)
---

# 긴 문서 쓰기 (ncm-longdoc)

NCM의 거친 개념에서 세부로 내려가는 병렬 생성 방식을 서브에이전트로 옮긴 절차입니다. 같은 단계의 섹션은 앞 단계 결과만 보고 동시에 씁니다. 중간 결과는 `.ncm/<run-id>/` 파일에 둡니다. 본문 전체를 당신(메인 세션)의 컨텍스트로 옮기지 않습니다.

요청: $ARGUMENTS

`SCRIPT` = `${CLAUDE_PLUGIN_ROOT}/scripts/ncm.sh` (항상 이 절대 경로 그대로, Bash 호출 하나에 명령 하나씩. `cd`, `&&`, `;`, `$(...)`로 묶으면 권한 확인이 뜹니다.)

## 0. 경로 선택 (경계값은 이 표 한 곳에만 있습니다)
요청에서 예상 분량(공백 포함 글자 수)을 읽습니다. 말하지 않았으면 문서 종류로 어림하고 그 값을 계획에 적습니다.

| 예상 분량 | 경로 | levels | 검수 기본 |
| --- | --- | --- | --- |
| 1만 5천 자 미만 | 직접 쓰기(아래 A) | - | - |
| 1만 5천 ~ 2만 5천 자 미만 | 병렬(B) | 2 | 켬 |
| 2만 5천 자 이상 | 병렬(B) | 3 | 켬 |

근거: 이 플러그인의 평가에서 한 번에 쓰기는 약 8.6~11초/천 자였고, 병렬 절차는 계획과 요지 단계의 고정 시간(약 80~115초)이 있어 약 1만 5천 자에서 손익분기였습니다(`eval/RESULTS.md`). 경계값은 재측정으로 바꿉니다.

사용자가 명시하면 표보다 우선합니다: `parallel`(또는 병렬 절차를 원한다는 말)이면 짧아도 병렬, `levels N`이면 그 값, `fast`는 검수 생략, `review`는 검수 켬, `review-plan`은 계획을 보여 주고 한 번 확인, `notes-appendix`는 확인 필요 항목을 문서 끝 부록으로. 출력 파일 기본값은 `./<제목-슬러그>.md`. 기존 run-id(`.ncm/` 아래 폴더)를 말하면 그 폴더로 재개하며 병렬 경로입니다.

## A. 직접 쓰기 (1만 5천 자 미만)
병렬 절차를 쓰지 않습니다. 머릿속으로 구성을 정한 뒤 출력 파일에 한 번에 씁니다(Write 한 번). 규칙:
- 문체 하나로 통일(요청에 없으면 합니다체). 번역투("~에 대해", "~를 통해", 불필요한 피동) 피하기, 같은 내용 반복 금지, 소제목과 목록은 필요할 때만.
- 사용자 자료에 없고 확신할 수 없는 구체 수치, 인용, 출처, 버전은 쓰지 않습니다. "확인 필요" 같은 메모를 본문에 남기지 않습니다.
- 요청 분량의 ±15% 안으로 씁니다. 쓴 뒤 `SCRIPT count <출력 파일>`로 확인하고 벗어나면 한 번 고쳐 씁니다.
끝에 한 줄로 알립니다: 직접 썼고 병렬 절차를 쓰지 않은 이유(예상 분량), 글자 수, 출력 파일.

## B. 병렬 절차
### 1. L1 계획 (당신이 직접, 1회)
`SCRIPT init --levels <N> [run-id]` 가 실행 폴더(`.ncm/<run-id>`)를 출력합니다(이후 `RUN`, 절대 경로로 바꿔서). `SCRIPT mark <RUN> L1 start`.
`<RUN>/plan.md`를 `<RUN>/plan-format.md`(Read) 형식으로 씁니다. 품질의 대부분이 여기서 정해집니다. 섹션 3~15개, 섹션마다 "다루지 않을 것", 문체 한 줄, 전체 목표는 사용자가 요청한 분량 그대로, 섹션 목표 합은 그 95~105%. 섹션 제목 줄 `### s01 | 제목`과 `- 목표 분량: N자`는 스크립트가 읽습니다. 쓴 뒤 `SCRIPT targets <RUN>`을 실행해 `<id> <목표>` 목록을 얻고(경고가 나면 plan.md를 고침), `SCRIPT mark <RUN> L1 end`. 이미 `plan.md`가 있는 run-id면 다시 쓰지 않습니다.

### 2. 병렬 단계 공통 규칙
- 섹션 id는 `SCRIPT ids <RUN>`, 결과가 아직 없는 것은 `SCRIPT missing <RUN> <L2|L3|L4>`. 있는 파일은 다시 만들지 않습니다.
- 한 단계의 서브에이전트는 **한 메시지 안에서 한꺼번에** 호출합니다(20개가 상한, 넘으면 20개씩 묶어 순서대로).
- 호출 프롬프트는 `키=값` 줄만: `RUN`, `ID`, `STYLE`(= `<RUN>/style.md`), `MATERIALS`(그 섹션에 필요한 자료 경로와 범위만, 없으면 `none`). 작업자(`section-writer`)에게는 `TONE`(plan.md의 문체 줄), `TARGET`(그 섹션의 목표 글자 수), `SCRIPT`도 줍니다. 계획이나 요지를 프롬프트에 복사하지 않습니다.
- 작업자는 한 줄 영수증만 돌려줍니다. 모두 끝난 뒤 다음 단계로 갑니다.
- 단계가 끝나면 `SCRIPT missing`을 봅니다. 남았으면 그 항목만 한 번 다시 부르고, 그래도 남으면 넘어갑니다(조립이 요지를 본문 자리에 넣고 `<!-- ncm: 생성 실패 -->`를 붙입니다).
- 단계 앞뒤로 `SCRIPT mark <RUN> <단계> start`, `... end <그 단계에서 부른 서브에이전트 수>`.

### 3. L2 요지 (`levels 2`면 건너뜀)
모든 섹션에 `ncm-longdoc:section-gist`를 한꺼번에 호출. 결과 `<RUN>/L2/<id>.md`.

### 4. L3 본문과 분량 보정
모든 섹션에 `ncm-longdoc:section-writer`를 한꺼번에 호출(`MODE=section`, `levels 4`면 `MODE=outline` 뒤 `SCRIPT missing <RUN> L4`의 `<id>-<pNN>` 항목마다 `MODE=paragraph`, `PARAGRAPH=pNN`, `TARGET`은 그 문단의 약 500자). 결과 `<RUN>/L3/<id>.md`(문단은 `L4/`).
끝나면 `SCRIPT sizes <RUN>`을 실행합니다. `over`나 `under`인 섹션이 있으면 그 섹션만 `MODE=revise`, `ISSUES=분량: 목표 <T>자 대비 현재 <A>자. 목표의 85~115% 안으로 줄이거나 채울 것`으로 한꺼번에 한 번 다시 부르고 `sizes`를 다시 실행합니다(`fast`에서도 합니다).
`SCRIPT notes <RUN>`으로 작업자가 남긴 확인 필요 항목을 모읍니다(문서 본문에는 들어가지 않습니다).

### 5. 조립과 검수
1. `SCRIPT assemble <RUN> <RUN>/draft.md` (본문을 직접 읽어 옮기지 않습니다. 내부 표현이 남았으면 경고가 나옵니다).
2. 검수를 끄면(`fast`) 3~4를 건너뛰고 5로.
3. `SCRIPT mark <RUN> review start`, `ncm-longdoc:consistency-reviewer` 하나 호출(`RUN`, `DRAFT=<RUN>/draft.md`, `STYLE`, `TONE`, `SIZES=<RUN>/sizes.txt`). 결과 `<RUN>/review.json`.
4. 지적이 있으면 **지적받은 섹션만** `section-writer`(`MODE=revise`, `ISSUES=<그 섹션의 fix>`, `TONE`, `TARGET`, `SCRIPT`)로 한꺼번에 고칩니다. 전체를 다시 쓰지 않습니다. `SCRIPT fixed <RUN> <수>`, `SCRIPT mark <RUN> review end <1 + 고친 수>`.
5. `SCRIPT assemble <RUN> <출력 파일>`(`notes-appendix`면 끝에 `--notes-appendix`). 경고가 나오면 사용자에게 줄 번호와 함께 알립니다.

### 6. 마무리
`SCRIPT summary <RUN> <출력 파일>`의 한 줄을 사용자의 언어로 알립니다(섹션 수, 단계별 시간, 서브에이전트 호출 수, 실패 항목, 고친 섹션 수, 확인 필요 N건과 `notes.md` 경로, 출력 파일). 본문을 대화에 다시 붙이지 않습니다. 실패 항목이 있으면 어느 섹션인지 말하고, 같은 run-id로 다시 부르면 그 부분만 다시 시도한다고 알립니다.
