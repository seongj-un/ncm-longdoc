# 변경 기록

## 0.1.0 (미출시)

- 긴 문서 쓰기 스킬 `/ncm-longdoc:write`: L1 계획(메인 세션), L2 섹션 요지와 L3 섹션 본문(서브에이전트 병렬), 일관성 검수 후 지적된 섹션만 재작성.
- `levels 2|3|4`, `fast`(검수 생략), `review-plan`(계획 확인), 같은 run-id로 이어서 하기.
- 서브에이전트 `section-gist`, `section-writer`, `consistency-reviewer`.
- 한국어 작성 지침 `skills/write/references/korean-style.md`.
- 조립·재개·시간 기록 스크립트 `scripts/ncm.sh`(의존성 없음, macOS 기본 bash 3.2와 Linux).
- 평가 스크립트 `eval/`: 한국어 요청 3개, 플러그인 없이 쓰기(A), levels 3 + 검수(B), fast(C) 비교와 쌍대 심사.
- 분량 기준 경로 선택: 예상 1만 5천 자 미만은 병렬 절차 없이 직접 쓰기, 1만 5천~2만 5천 자 `levels 2`, 그 이상 `levels 3`(`parallel`, `levels N`으로 덮어쓰기).
- 섹션 작업자가 목표 분량 ±15%를 `ncm.sh count`로 확인하며 쓰고, 조립 전 `ncm.sh sizes`가 벗어난 섹션만 다시 쓰게 합니다.
- 본문에 "확인 필요", 계획, 용어집 같은 내부 표현을 쓰지 않고 `notes.md`로 모음(`notes-appendix` 옵션). 조립 후 `ncm.sh lint`가 남은 표현을 경고합니다.
- 문체를 계획에서 정한 하나로 고정(`TONE`), 검수 항목에 분량, 메타 언급, 깨진 참조, 문체 혼입 추가.
- 사용량 절감(1차 로그 분석 기반, 추정치는 `eval/COST.md`): 작업자를 포그라운드로 한꺼번에 호출, `ncm.sh phase`로 단계 전환을 한 번의 호출로 처리, `ncm.sh context`로 작업자가 읽을 파일을 하나로 합침, 에이전트 `omitClaudeMd`와 `maxTurns` 축소, 옵션 `gist=main`(요지를 메인이 작성), 에이전트별 `effort` 주석.
- 비용 옵션 `workers=fork`(메인 캐시 공유), `worker-model`, `max-sections`와 작업자 규칙 파일 `worker-rules.md`(기본 꺼짐, 추정만 있고 미실행).
- 평가 도구: `eval/cost_breakdown.py`(단계별 비용 분석), `eval/cost_estimate.py`(절감 추정), 심사 실패는 `.failed`로 남기고 체인을 멈춤.
- 저장소 자체가 Claude Code 마켓플레이스(`ncm-longdoc`).
- 알려진 한계: 읽기·요약은 아직 없음, Windows 미지원(2단계), 한국어 문체 지침만 있음.
