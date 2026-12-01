# Rust로 만드는 CLI 도구 개발 실무 핸드북

## 이 문서를 읽기 전에

이 핸드북은 Python, Go, Node.js, Shell 같은 다른 언어로 명령줄 도구(CLI)를 만들어 본 경험이 있고, 이제 막 Rust를 배우기 시작한 개발자를 위해 썼습니다. Rust 문법 자체를 처음부터 설명하지는 않습니다. 대신 "CLI 도구를 실제로 만들고 배포하고 유지보수할 때 무엇을 어떻게 결정해야 하는가"에 집중합니다.

문서 전체에서 `logscan`이라는 가상의 도구를 예제로 사용합니다. `logscan`은 로그 파일에서 패턴을 검색하고(`search`), 수준별 통계를 내고(`stats`), 셸 자동완성 스크립트를 생성하는(`completions`) 작은 도구입니다. 각 장의 예제는 이 도구의 일부라고 생각하고 읽으면 흐름을 따라가기 쉽습니다.

몇 가지 약속을 먼저 말씀드립니다.

- 크레이트(라이브러리)의 버전 번호는 빠르게 바뀝니다. 확신할 수 없는 버전 번호나 수치는 "확인 필요"로 표시했습니다. 실제 프로젝트에서는 `cargo add 크레이트명`으로 최신 버전을 추가하고, 각 크레이트의 문서(docs.rs)와 변경 이력을 직접 확인하시기 바랍니다.
- 예제 코드는 개념을 보여 주기 위해 단순화했습니다. 그대로 복사해 쓰기보다는 구조와 의도를 참고하시기 바랍니다.
- 각 장 끝에는 "흔한 실수" 절을 두었습니다. 다른 언어의 습관을 그대로 가져왔을 때 Rust에서 자주 부딪히는 문제를 중심으로 정리했습니다.

---

## 1장. Rust로 CLI를 만드는 이유와 프로젝트 시작

### 1.1 왜 Rust인가

CLI 도구는 "설치가 쉽고, 빨리 시작하고, 예측 가능하게 동작해야 한다"는 요구를 받습니다. Rust는 이 요구에 잘 맞는 특성을 가지고 있습니다.

첫째, **단일 실행 파일 배포**가 쉽습니다. Rust 프로그램은 기본적으로 네이티브 실행 파일로 컴파일되고, 런타임이나 인터프리터를 따로 설치할 필요가 없습니다. Python 도구를 배포할 때 겪는 가상 환경 문제나 Node.js 도구의 `node_modules` 문제를 피할 수 있습니다. Go와 비슷한 장점이지만, Rust는 가비지 컬렉터가 없어 메모리 사용량과 지연이 더 예측 가능합니다.

둘째, **빠른 시작 시간**입니다. CLI 도구는 셸 스크립트 안에서 수천 번 호출되기도 합니다. 인터프리터 기동 비용이 없다는 점은 생각보다 큰 차이를 만듭니다.

셋째, **컴파일러가 잡아 주는 오류의 범위가 넓습니다.** 소유권과 빌림 검사, `Result`와 `Option`을 통한 명시적 오류 처리, 철저한 `match` 검사 덕분에 "파일이 없을 때", "입력이 UTF-8이 아닐 때" 같은 경계 상황을 컴파일 단계에서 강제로 고민하게 됩니다.

넷째, **생태계가 CLI 친화적**입니다. 인자 파싱(clap), 오류 처리(anyhow, thiserror), 직렬화(serde), 병렬 처리(rayon), 테스트(assert_cmd, insta) 등 CLI 개발에 필요한 도구가 성숙해 있습니다. ripgrep, fd, bat 같은 널리 쓰이는 도구들이 Rust로 작성되어 있어 참고할 실전 코드도 많습니다.

물론 단점도 있습니다. 컴파일 시간이 길고, 학습 곡선이 가파르며, 간단한 일회성 스크립트에는 과합니다. "수십 줄짜리 자동화 스크립트"라면 셸이나 Python이 낫습니다. 반대로 "여러 사람이 오래 쓰고, 여러 플랫폼에 배포하고, 성능이 중요한 도구"라면 Rust를 고려할 가치가 충분합니다.

### 1.2 도구 체인 준비

Rust 도구 체인은 `rustup`으로 설치하고 관리합니다. `rustup`은 컴파일러(`rustc`), 빌드 도구이자 패키지 관리자(`cargo`), 표준 라이브러리, 그리고 `rustfmt`, `clippy` 같은 보조 도구를 함께 관리합니다.

```bash
# 설치 후 확인
rustc --version
cargo --version

# 코드 포매터와 린터 추가
rustup component add rustfmt clippy
```

팀 프로젝트라면 저장소 루트에 `rust-toolchain.toml`을 두어 도구 체인을 고정할 수 있습니다.

```toml
# rust-toolchain.toml
[toolchain]
channel = "stable"          # 특정 버전으로 고정하려면 "1.xx.0" 형식 (버전은 확인 필요)
components = ["rustfmt", "clippy"]
```

### 1.3 프로젝트 생성

```bash
cargo new logscan
cd logscan
cargo run -- --help
```

`cargo run` 뒤의 `--`는 "여기부터는 cargo가 아니라 내 프로그램에 전달할 인자"라는 뜻입니다. 이 구분을 잊으면 `cargo run --help`가 cargo 자체의 도움말을 보여 주어 당황하게 됩니다.

의존성은 `Cargo.toml`을 직접 편집하기보다 `cargo add`를 쓰는 편이 안전합니다. 최신 호환 버전을 자동으로 넣어 주고, 기능 플래그도 함께 지정할 수 있습니다.

```bash
cargo add clap --features derive,env
cargo add anyhow thiserror
cargo add serde --features derive
cargo add toml regex
cargo add --dev assert_cmd predicates tempfile insta
```

결과로 만들어지는 `Cargo.toml`은 대략 다음과 같습니다.

```toml
[package]
name = "logscan"
version = "0.1.0"
edition = "2021"            # 최신 에디션(2024) 사용 가능 여부는 도구 체인 버전에 따라 확인 필요
rust-version = "1.xx"       # 지원하는 최소 Rust 버전(MSRV), 실제 값은 확인 필요
description = "로그 파일을 검색하고 집계하는 도구"
license = "MIT OR Apache-2.0"

[dependencies]
anyhow = "1"
clap = { version = "4", features = ["derive", "env"] }
regex = "1"
serde = { version = "1", features = ["derive"] }
thiserror = "2"
toml = "확인 필요"          # cargo add가 넣어 준 버전을 그대로 사용

[dev-dependencies]
assert_cmd = "2"
predicates = "3"
tempfile = "3"
insta = "1"
```

### 1.4 디렉터리 구조

작은 도구라도 처음부터 **라이브러리 크레이트와 바이너리 크레이트를 분리**하는 구조를 권장합니다. `src/main.rs`는 얇게 유지하고, 실제 로직은 `src/lib.rs` 아래에 둡니다.

```
logscan/
├── Cargo.toml
├── Cargo.lock            # 바이너리 프로젝트는 반드시 커밋
├── rust-toolchain.toml
├── src/
│   ├── main.rs           # 진입점: 파싱, 로깅 초기화, 오류 → 종료 코드 변환
│   ├── lib.rs            # 공개 API: run() 등
│   ├── cli.rs            # clap 정의
│   ├── config.rs         # 설정 파일 로딩과 병합
│   ├── error.rs          # 도메인 오류 타입
│   ├── input.rs          # 파일/표준 입력 열기
│   ├── search.rs         # 검색 핵심 로직
│   ├── logging.rs        # 로깅 초기화
│   ├── report.rs         # 오류 보고와 종료 코드
│   ├── output.rs         # 출력 형식(텍스트, JSON)과 색상
│   └── commands/
│       ├── mod.rs
│       ├── search.rs
│       └── stats.rs
├── tests/
│   ├── cli.rs            # 통합 테스트(실행 파일을 직접 실행)
│   └── snapshots/        # insta 스냅샷
├── benches/              # 성능 측정
└── xtask/                # (선택) 빌드 보조 작업: man 페이지, 자동완성 생성 등
```

이렇게 나누면 세 가지 이점이 있습니다. 첫째, 핵심 로직을 단위 테스트하기 쉽습니다. 둘째, 나중에 같은 로직을 다른 바이너리나 라이브러리 사용자에게 제공할 수 있습니다. 셋째, `main.rs`가 "프로세스 수준의 관심사"(종료 코드, 표준 출력 잠금, 시그널)만 다루게 되어 책임이 분명해집니다.

```rust
// src/main.rs
use std::process::ExitCode;

use clap::Parser;
use logscan::cli::Cli;

fn main() -> ExitCode {
    let cli = Cli::parse();
    logscan::logging::init(cli.verbose, cli.quiet);

    match logscan::run(cli) {
        Ok(outcome) => outcome.exit_code(),
        Err(err) => logscan::report_error(&err),
    }
}
```

```rust
// src/lib.rs
pub mod cli;
pub mod commands;
pub mod config;
pub mod error;
pub mod input;    // 4장: 파일/표준 입력 열기
pub mod logging;
pub mod output;
pub mod search;   // 4장: 검색 핵심 로직

mod report;
pub use report::{report_error, Outcome};

pub fn run(cli: cli::Cli) -> anyhow::Result<Outcome> {
    let config = config::load(cli.config.as_deref())?;
    commands::dispatch(cli, config)
}
```

### 1.5 흔한 실수

- **`main.rs` 하나에 모든 코드를 넣는 것.** 처음에는 편하지만 테스트할 수 없는 코드가 쌓입니다. 처음부터 `lib.rs`로 분리하는 비용은 매우 작습니다.
- **`Cargo.lock`을 `.gitignore`에 넣는 것.** 바이너리를 배포하는 프로젝트는 잠금 파일을 커밋해야 재현 가능한 빌드가 됩니다.
- **디버그 빌드로 성능을 판단하는 것.** `cargo run`은 기본적으로 최적화 없는 디버그 빌드입니다. 속도가 느리다고 느껴지면 먼저 `cargo run --release`로 확인하시기 바랍니다.
- **`unwrap()`을 남발하는 것.** 프로토타입에서는 편하지만, CLI 도구에서 `unwrap()`이 실패하면 사용자에게 내부 패닉 메시지가 그대로 노출됩니다. 3장의 방식으로 오류를 전파하는 습관을 처음부터 들이는 편이 좋습니다.

---

## 2장. 인자 파싱(clap)과 설정 파일

### 2.1 clap derive 방식

Rust CLI에서 사실상 표준으로 쓰이는 인자 파서는 `clap`입니다. 구조체에 속성(attribute)을 붙여 선언하는 **derive 방식**과, 코드로 하나씩 조립하는 **builder 방식**이 있습니다. 대부분의 경우 derive 방식이 읽기 쉽고 타입 안전합니다.

```rust
// src/cli.rs
use std::path::PathBuf;

use clap::{Args, Parser, Subcommand, ValueEnum};

/// 로그 파일을 검색하고 집계합니다.
#[derive(Debug, Parser)]
#[command(name = "logscan", version, about, long_about = None)]
pub struct Cli {
    /// 출력을 자세하게 합니다 (-v, -vv, -vvv)
    #[arg(short, long, action = clap::ArgAction::Count, global = true)]
    pub verbose: u8,

    /// 오류 외의 진단 메시지를 출력하지 않습니다
    #[arg(short, long, global = true, conflicts_with = "verbose")]
    pub quiet: bool,

    /// 설정 파일 경로
    #[arg(long, value_name = "FILE", env = "LOGSCAN_CONFIG", global = true)]
    pub config: Option<PathBuf>,

    /// 색상 사용 여부
    #[arg(long, value_enum, default_value_t = ColorWhen::Auto, global = true)]
    pub color: ColorWhen,

    #[command(subcommand)]
    pub command: Command,
}

#[derive(Debug, Subcommand)]
pub enum Command {
    /// 패턴과 일치하는 줄을 출력합니다
    Search(SearchArgs),
    /// 로그 수준별 통계를 출력합니다
    Stats(StatsArgs),
    /// 셸 자동완성 스크립트를 생성합니다
    Completions {
        #[arg(value_enum)]
        shell: clap_complete::Shell,
    },
}

#[derive(Debug, Args)]
pub struct SearchArgs {
    /// 검색할 정규식
    pub pattern: String,

    /// 입력 파일 ("-"는 표준 입력)
    #[arg(default_value = "-")]
    pub paths: Vec<PathBuf>,

    /// 대소문자를 구분하지 않습니다
    #[arg(short = 'i', long, overrides_with = "case_sensitive")]
    pub ignore_case: bool,

    /// 대소문자를 구분합니다 (설정 파일의 ignore_case를 덮어씀)
    #[arg(long = "case-sensitive", overrides_with = "ignore_case")]
    pub case_sensitive: bool,

    /// 출력 형식
    #[arg(long, value_enum, default_value_t = OutputFormat::Text)]
    pub format: OutputFormat,

    /// 동시에 처리할 파일 수 (기본값: CPU 코어 수)
    #[arg(short = 'j', long)]
    pub jobs: Option<usize>,
}

#[derive(Debug, Args)]
pub struct StatsArgs {
    #[arg(default_value = "-")]
    pub paths: Vec<PathBuf>,
}

#[derive(Debug, Clone, Copy, ValueEnum)]
pub enum OutputFormat {
    Text,
    Json,
}

#[derive(Debug, Clone, Copy, ValueEnum)]
pub enum ColorWhen {
    Auto,
    Always,
    Never,
}
```

몇 가지를 짚어 보겠습니다.

- **문서 주석(`///`)이 곧 도움말**이 됩니다. 별도의 `help = "..."` 문자열을 쓰지 않아도 됩니다.
- `version`은 `Cargo.toml`의 버전을 자동으로 가져옵니다.
- `global = true`인 옵션은 하위 명령 앞뒤 어디에 와도 인식됩니다(`logscan -v search ...`와 `logscan search -v ...` 모두 가능).
- `ValueEnum`을 쓰면 허용 값 목록이 도움말과 자동완성에 반영되고, 잘못된 값은 파싱 단계에서 거부됩니다. 문자열로 받아서 나중에 `match`하는 것보다 훨씬 안전합니다.
- `env = "LOGSCAN_CONFIG"`는 `env` 기능 플래그가 켜져 있어야 동작합니다.

### 2.2 파서 정의 자체를 테스트하기

clap은 정의가 잘못되었을 때(예: 짧은 옵션 이름 중복) 실행 시점에 패닉합니다. 이를 테스트로 미리 잡을 수 있습니다.

```rust
#[cfg(test)]
mod tests {
    use super::*;
    use clap::CommandFactory;

    #[test]
    fn cli_definition_is_valid() {
        Cli::command().debug_assert();
    }
}
```

### 2.3 셸 자동완성 생성

`clap_complete` 크레이트를 쓰면 bash, zsh, fish, PowerShell 등의 자동완성 스크립트를 생성할 수 있습니다.

```rust
use clap::CommandFactory;

fn print_completions(shell: clap_complete::Shell) {
    let mut cmd = crate::cli::Cli::command();
    let name = cmd.get_name().to_string();
    clap_complete::generate(shell, &mut cmd, name, &mut std::io::stdout());
}
```

사용자는 `logscan completions zsh > ~/.zfunc/_logscan`처럼 설치합니다. man 페이지는 `clap_mangen`으로 비슷하게 생성할 수 있으며, 보통 릴리스 빌드 과정(10장)에서 함께 만들어 패키지에 포함합니다.

### 2.4 설정 파일

많은 CLI 도구는 자주 쓰는 옵션을 설정 파일에 저장할 수 있게 합니다. 이때 가장 중요한 것은 **우선순위 규칙을 명확히 정하고 문서화하는 것**입니다. 일반적인 관례는 다음과 같습니다.

1. 명령줄 인자 (가장 높음)
2. 환경 변수
3. 프로젝트 설정 파일 (예: `./.logscan.toml`)
4. 사용자 설정 파일 (예: `~/.config/logscan/config.toml`)
5. 내장 기본값 (가장 낮음)

설정 파일 경로는 운영체제마다 관례가 다릅니다. Linux는 XDG 규칙(`$XDG_CONFIG_HOME` 또는 `~/.config`), macOS는 `~/Library/Application Support`, Windows는 `%APPDATA%`를 씁니다. 이 차이를 직접 처리하지 말고 `directories` 같은 크레이트를 쓰는 편이 좋습니다. 다만 macOS에서도 `~/.config`를 기대하는 개발자 사용자가 많으므로, 어떤 경로를 쓸지는 의도적으로 결정하고 `--help`나 문서에 경로를 명시하시기 바랍니다.

```rust
// src/config.rs
use std::fs;
use std::path::{Path, PathBuf};

use anyhow::Context;
use serde::Deserialize;

#[derive(Debug, Default, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct FileConfig {
    pub ignore_case: Option<bool>,
    pub jobs: Option<usize>,
    pub exclude: Vec<String>,
}

fn default_path() -> Option<PathBuf> {
    directories::ProjectDirs::from("", "", "logscan")
        .map(|dirs| dirs.config_dir().join("config.toml"))
}

pub fn load(explicit: Option<&Path>) -> anyhow::Result<FileConfig> {
    let path = match explicit {
        // 사용자가 명시한 파일은 없으면 오류입니다.
        Some(p) => p.to_path_buf(),
        // 기본 경로의 파일은 없어도 괜찮습니다.
        None => match default_path() {
            Some(p) if p.exists() => p,
            _ => return Ok(FileConfig::default()),
        },
    };

    let text = fs::read_to_string(&path)
        .with_context(|| format!("설정 파일을 읽을 수 없습니다: {}", path.display()))?;
    let config: FileConfig = toml::from_str(&text)
        .with_context(|| format!("설정 파일 형식이 잘못되었습니다: {}", path.display()))?;
    Ok(config)
}
```

명령줄 인자와 설정 파일을 병합하는 코드는 별도의 "최종 설정" 구조체로 만드는 것이 깔끔합니다.

```rust
pub struct SearchSettings {
    pub ignore_case: bool,
    pub jobs: usize,
    pub exclude: Vec<String>,
}

impl SearchSettings {
    pub fn resolve(args: &crate::cli::SearchArgs, file: &FileConfig) -> Self {
        let ignore_case = if args.ignore_case {
            true
        } else if args.case_sensitive {
            false
        } else {
            file.ignore_case.unwrap_or(false)
        };
        let jobs = args
            .jobs
            .or(file.jobs)
            .unwrap_or_else(|| std::thread::available_parallelism().map_or(1, |n| n.get()));
        Self { ignore_case, jobs, exclude: file.exclude.clone() }
    }
}
```

`deny_unknown_fields`는 설정 파일의 오타(`ignore_cse = true`)를 조용히 무시하지 않고 오류로 알려 줍니다. 반면 새 버전에서 추가한 키를 구 버전이 읽으면 오류가 나므로, 하위 호환성이 중요한 경우에는 경고만 출력하는 방식을 택하기도 합니다.

### 2.5 흔한 실수

- **불리언 플래그로 "지정 안 함"과 "거짓"을 구분하지 못하는 것.** `bool` 필드는 플래그가 없으면 `false`이므로, 설정 파일의 `true`를 명령줄에서 끌 방법이 없어집니다. 위 예제처럼 `--case-sensitive` 같은 반대 플래그를 두거나 `Option<bool>`을 쓰시기 바랍니다.
- **경로를 `String`으로 받는 것.** 파일 경로는 UTF-8이 아닐 수 있습니다. `PathBuf`로 받아야 합니다.
- **설정 파일 오류를 조용히 무시하는 것.** 파싱에 실패했을 때 기본값으로 진행하면 사용자는 설정이 왜 적용되지 않는지 알 수 없습니다. 어떤 파일의 어디가 잘못되었는지 알려 주어야 합니다.
- **환경 변수 이름 충돌.** `CONFIG`, `DEBUG` 같은 일반적인 이름 대신 도구 이름을 접두사로 붙이시기 바랍니다(`LOGSCAN_CONFIG`).
- **도움말에 기본값과 우선순위를 쓰지 않는 것.** 사용자가 가장 먼저 보는 문서는 `--help`입니다.

---

## 3장. 오류 처리(thiserror, anyhow)와 종료 코드

### 3.1 두 크레이트의 역할 분담

Rust에서는 예외 대신 `Result<T, E>`로 오류를 표현합니다. CLI 개발에서는 보통 두 크레이트를 함께 씁니다.

- **thiserror**: 라이브러리 쪽에서 **구체적인 오류 타입**을 정의할 때 씁니다. 호출자가 오류 종류에 따라 분기해야 할 때 유용합니다.
- **anyhow**: 애플리케이션 쪽에서 **오류를 모아서 문맥을 붙이고 보고**할 때 씁니다. 어떤 오류든 `anyhow::Error`로 담을 수 있고, `.context()`로 "무엇을 하다가 실패했는지"를 덧붙일 수 있습니다.

간단한 원칙은 이렇습니다. "호출자가 오류의 종류를 보고 다르게 행동해야 한다면 thiserror로 타입을 만들고, 사람에게 보여 주기만 하면 된다면 anyhow로 문맥을 붙입니다."

### 3.2 thiserror로 도메인 오류 정의

```rust
// src/error.rs
use std::path::PathBuf;

#[derive(Debug, thiserror::Error)]
pub enum ScanError {
    #[error("입력 파일을 열 수 없습니다: {path}")]
    OpenInput {
        path: PathBuf,
        #[source]
        source: std::io::Error,
    },

    #[error("잘못된 정규식입니다")]
    InvalidPattern(#[from] regex::Error),

    #[error("설정 값이 올바르지 않습니다: {0}")]
    InvalidConfig(String),
}
```

`#[source]`는 원인 오류를 연결해 오류 체인을 만들고, `#[from]`은 `?` 연산자가 자동으로 변환할 수 있게 `From` 구현을 만들어 줍니다. 오류 메시지에는 원인 오류의 내용을 중복해서 넣지 않는 것이 관례입니다. 원인은 체인을 따라 출력되기 때문입니다.

### 3.3 anyhow로 문맥 붙이기

```rust
use anyhow::{bail, Context, Result};

pub fn read_patterns(path: &std::path::Path) -> Result<Vec<String>> {
    let text = std::fs::read_to_string(path)
        .with_context(|| format!("패턴 파일을 읽는 중 실패했습니다: {}", path.display()))?;

    let patterns: Vec<String> = text
        .lines()
        .map(str::trim)
        .filter(|l| !l.is_empty() && !l.starts_with('#'))
        .map(String::from)
        .collect();

    if patterns.is_empty() {
        bail!("패턴 파일에 유효한 패턴이 없습니다: {}", path.display());
    }
    Ok(patterns)
}
```

`anyhow::Error`를 `{:#}` 형식으로 출력하면 체인 전체가 한 줄에 `:`로 이어져 나옵니다. `{:?}` 형식은 여러 줄로 "Caused by:" 목록을 보여 주고, `RUST_BACKTRACE` 환경 변수가 설정되어 있으면 백트레이스도 포함합니다. 사용자에게는 `{:#}`를, 디버깅용으로는 `{:?}`를 쓰는 것이 일반적입니다.

### 3.4 종료 코드 설계

종료 코드는 셸 스크립트와 CI가 도구의 결과를 판단하는 유일한 수단입니다. 따라서 종료 코드는 **공개 API의 일부**로 취급해야 합니다.

널리 쓰이는 관례는 다음과 같습니다.

| 코드 | 의미 | 비고 |
|---|---|---|
| 0 | 성공 | |
| 1 | 일반 실패, 또는 grep 계열에서 "일치 없음" | 도구마다 의미가 다르므로 문서화 필요 |
| 2 | 사용법 오류 | clap은 인자 오류 시 2로 종료합니다 |
| 64~78 | BSD `sysexits.h` 관례 | 64 사용법, 65 데이터 오류, 66 입력 없음, 70 내부 오류, 74 I/O 오류, 78 설정 오류 등 |
| 101 | Rust 패닉(unwind 시) | 직접 쓰지 않습니다 |
| 128+N | 시그널 N으로 종료(셸 관례) | 예: Ctrl-C는 130 |

`logscan`은 grep과 비슷하게 동작하므로 다음처럼 정하겠습니다. 0은 일치 있음, 1은 일치 없음, 2는 사용법 오류, 그리고 그 외 오류는 sysexits 관례를 따릅니다.

```rust
// src/report.rs
use std::io;
use std::process::ExitCode;

use crate::error::ScanError;

pub enum Outcome {
    Matched,
    NoMatch,
}

impl Outcome {
    pub fn exit_code(&self) -> ExitCode {
        match self {
            Outcome::Matched => ExitCode::SUCCESS,
            Outcome::NoMatch => ExitCode::from(1),
        }
    }
}

pub fn report_error(err: &anyhow::Error) -> ExitCode {
    // 파이프가 닫힌 경우(예: `logscan ... | head`)는 정상 종료로 취급합니다.
    if is_broken_pipe(err) {
        return ExitCode::SUCCESS;
    }
    eprintln!("logscan: 오류: {err:#}");
    ExitCode::from(classify(err))
}

fn is_broken_pipe(err: &anyhow::Error) -> bool {
    err.chain().any(|cause| {
        cause
            .downcast_ref::<io::Error>()
            .is_some_and(|e| e.kind() == io::ErrorKind::BrokenPipe)
    })
}

fn classify(err: &anyhow::Error) -> u8 {
    for cause in err.chain() {
        if let Some(scan) = cause.downcast_ref::<ScanError>() {
            return match scan {
                ScanError::OpenInput { .. } => 66,    // EX_NOINPUT
                ScanError::InvalidPattern(_) => 65,   // EX_DATAERR
                ScanError::InvalidConfig(_) => 78,    // EX_CONFIG
            };
        }
        if cause.downcast_ref::<io::Error>().is_some() {
            return 74; // EX_IOERR
        }
    }
    70 // EX_SOFTWARE: 분류되지 않은 오류
}
```

`main`이 `Result<(), E>`를 반환하게 할 수도 있지만, 그 경우 오류 메시지가 `Debug` 형식으로 출력되고 종료 코드도 항상 1이 됩니다. 종료 코드를 세밀하게 다루려면 위처럼 `ExitCode`를 직접 반환하는 편이 좋습니다.

### 3.5 패닉 처리

패닉은 "프로그램의 버그"를 뜻합니다. 사용자 입력 오류로 패닉이 나서는 안 됩니다. 그래도 버그는 생기므로, 패닉이 났을 때 사용자에게 보고 방법을 알려 주는 것이 친절합니다. `std::panic::set_hook`으로 직접 메시지를 바꾸거나, `human-panic` 같은 크레이트를 쓸 수 있습니다.

```rust
fn install_panic_hook() {
    let default_hook = std::panic::take_hook();
    std::panic::set_hook(Box::new(move |info| {
        eprintln!("logscan 내부 오류가 발생했습니다. 이 메시지와 함께 이슈를 등록해 주십시오.");
        eprintln!("버전: {}", env!("CARGO_PKG_VERSION"));
        default_hook(info);
    }));
}
```

릴리스 프로파일에서 `panic = "abort"`를 설정하면 패닉 시 스택 풀기(unwind) 없이 즉시 중단되어 바이너리가 작아지지만, 종료 코드가 101이 아닌 시그널(SIGABRT) 종료가 되고 `Drop`에 의존한 정리 작업(임시 파일 삭제, 터미널 상태 복원 등)이 실행되지 않습니다. 이 차이를 이해하고 선택하시기 바랍니다.

### 3.6 흔한 실수

- **`Box<dyn Error>`와 `String` 오류를 섞어 쓰는 것.** 오류 체인이 끊기고 원인을 잃습니다. 애플리케이션 계층은 anyhow로 통일하시기 바랍니다.
- **문맥 없는 오류 메시지.** "No such file or directory (os error 2)"만으로는 어떤 파일인지 알 수 없습니다. 경로와 동작을 `.with_context()`로 반드시 붙이시기 바랍니다.
- **라이브러리 코드에서 anyhow를 반환하는 것.** 호출자가 오류 종류로 분기할 수 없게 됩니다. 공개 라이브러리 API에는 thiserror 타입을 쓰시기 바랍니다.
- **오류를 표준 출력에 쓰는 것.** 오류와 진단은 항상 표준 오류(stderr)로 보내야 파이프라인의 데이터가 오염되지 않습니다.
- **모든 실패를 종료 코드 1로 뭉뚱그리는 것.** 스크립트가 "일치 없음"과 "파일 없음"을 구분할 수 없게 됩니다.
- **`format!("{}", e)`로 체인을 잃는 것.** 최상위 오류의 메시지만 출력되어 원인이 사라집니다. anyhow 오류는 `{:#}`로 출력하시기 바랍니다.

---

## 4장. 파일과 표준 입출력 다루기

### 4.1 표준 입력과 파일을 같은 방식으로 다루기

유닉스 철학을 따르는 CLI는 파일 경로 대신 `-`를 받으면 표준 입력을 읽습니다. 트레이트 객체(`Box<dyn BufRead>`)를 쓰면 두 경우를 하나의 코드로 처리할 수 있습니다.

```rust
use std::fs::File;
use std::io::{self, BufRead, BufReader};
use std::path::Path;

use crate::error::ScanError;

pub fn open_input(path: &Path) -> Result<Box<dyn BufRead>, ScanError> {
    if path == Path::new("-") {
        Ok(Box::new(io::stdin().lock()))
    } else {
        let file = File::open(path).map_err(|source| ScanError::OpenInput {
            path: path.to_path_buf(),
            source,
        })?;
        Ok(Box::new(BufReader::new(file)))
    }
}
```

표준 입력이 터미널에 연결되어 있는데 사용자가 파일을 지정하지 않았다면, 프로그램은 입력을 기다리며 멈춘 것처럼 보입니다. 이때 안내 메시지를 표준 오류에 출력해 주면 친절합니다.

```rust
use std::io::IsTerminal;

if path == Path::new("-") && io::stdin().is_terminal() {
    eprintln!("logscan: 표준 입력에서 읽는 중입니다 (끝내려면 Ctrl-D, Windows는 Ctrl-Z)");
}
```

### 4.2 표준 출력은 잠그고 버퍼링하기

`println!`은 호출할 때마다 표준 출력의 전역 잠금을 얻고, 표준 출력은 줄 단위로 버퍼링됩니다. 수십만 줄을 출력하는 루프에서 `println!`을 쓰면 눈에 띄게 느려집니다. 출력이 많은 경로에서는 잠금을 한 번만 얻고 `BufWriter`로 감싸시기 바랍니다.

```rust
use std::io::{self, BufRead, BufWriter, Write};

pub fn write_matches<R: BufRead>(
    reader: R,
    re: &regex::Regex,
    out: &mut impl Write,
) -> io::Result<usize> {
    let mut count = 0;
    for line in reader.lines() {
        let line = line?;
        if re.is_match(&line) {
            writeln!(out, "{line}")?;
            count += 1;
        }
    }
    Ok(count)
}

fn run_search(reader: impl BufRead, re: &regex::Regex) -> anyhow::Result<usize> {
    let stdout = io::stdout();
    let mut out = BufWriter::new(stdout.lock());
    let n = write_matches(reader, re, &mut out)?;
    out.flush()?; // 반드시 명시적으로 flush하여 오류를 확인합니다
    Ok(n)
}
```

함수가 `impl Write`를 받도록 만든 점에 주목하시기 바랍니다. 실제 실행에서는 표준 출력을, 테스트에서는 `Vec<u8>`을 넘길 수 있어 7장의 단위 테스트가 쉬워집니다.

### 4.3 깨진 파이프(Broken pipe)

`logscan search ERROR big.log | head -n 5`처럼 출력을 받는 쪽이 먼저 종료되면, 이후의 쓰기는 `BrokenPipe` 오류를 반환합니다. Rust 프로그램은 시작 시 `SIGPIPE`를 무시하도록 설정되므로, C 프로그램처럼 조용히 종료되지 않고 쓰기 오류가 발생합니다. 이때 `println!`을 쓰고 있었다면 패닉 메시지가 출력됩니다.

해결 방법은 두 가지입니다. 하나는 3장에서 보인 것처럼 `write!`/`writeln!`으로 오류를 전파하고, 최상위에서 `BrokenPipe`를 정상 종료로 처리하는 것입니다. 다른 하나는 유닉스에서 `SIGPIPE`를 기본 동작으로 되돌리는 것인데, 이 방법은 `libc` 의존성과 `unsafe` 코드가 필요하고 플랫폼별 차이가 있으므로 첫 번째 방법을 권장합니다.

### 4.4 UTF-8이 아닌 데이터

`BufRead::lines()`와 `read_to_string()`은 입력이 올바른 UTF-8이 아니면 오류를 반환합니다. 로그 파일에는 깨진 바이트가 섞여 있는 경우가 흔하므로, 바이트 단위로 처리하는 편이 견고합니다.

```rust
use std::io::{self, BufRead, Write};

use regex::bytes::Regex;

pub fn scan_bytes<R: BufRead, W: Write>(mut reader: R, re: &Regex, out: &mut W) -> io::Result<usize> {
    let mut buf = Vec::with_capacity(4096);
    let mut count = 0;
    loop {
        buf.clear();
        if reader.read_until(b'\n', &mut buf)? == 0 {
            break;
        }
        if re.is_match(&buf) {
            out.write_all(&buf)?;
            count += 1;
        }
    }
    Ok(count)
}
```

화면에 표시할 때만 `String::from_utf8_lossy`로 변환하면 됩니다. 경로도 마찬가지입니다. `Path`를 출력할 때는 `path.display()`를 쓰고, `to_str().unwrap()`은 쓰지 않습니다.

### 4.5 안전하게 파일 쓰기

설정 파일이나 결과 파일을 덮어쓸 때, 쓰는 도중 프로그램이 중단되면 반쯤 쓴 파일이 남습니다. 같은 디렉터리에 임시 파일을 만들고 다 쓴 뒤 이름을 바꾸는 **원자적 교체** 방식을 쓰시기 바랍니다.

```rust
use std::io::Write;
use std::path::Path;

use anyhow::Context;

pub fn write_atomically(path: &Path, contents: &[u8]) -> anyhow::Result<()> {
    let dir = path
        .parent()
        .filter(|p| !p.as_os_str().is_empty())
        .unwrap_or(Path::new("."));
    let mut tmp = tempfile::NamedTempFile::new_in(dir)
        .with_context(|| format!("임시 파일을 만들 수 없습니다: {}", dir.display()))?;
    tmp.write_all(contents)?;
    tmp.as_file().sync_all()?;
    tmp.persist(path)
        .with_context(|| format!("파일을 교체할 수 없습니다: {}", path.display()))?;
    Ok(())
}
```

임시 파일을 `/tmp`에 만들고 대상 경로로 옮기면, 두 경로가 다른 파일 시스템에 있을 때 이름 바꾸기가 실패합니다. 반드시 대상과 같은 디렉터리에 만드시기 바랍니다.

### 4.6 디렉터리 순회

재귀 순회에는 `walkdir`를, `.gitignore` 규칙까지 존중해야 한다면 ripgrep에서 쓰는 `ignore` 크레이트를 고려하시기 바랍니다. 심볼릭 링크를 따라갈지, 순환 링크를 어떻게 처리할지, 권한 오류가 난 디렉터리를 건너뛸지를 명시적으로 결정해야 합니다.

```rust
for entry in walkdir::WalkDir::new(root).follow_links(false) {
    let entry = match entry {
        Ok(e) => e,
        Err(err) => {
            tracing::warn!("건너뜀: {err}");
            continue; // 하나의 권한 오류로 전체 작업을 중단하지 않습니다
        }
    };
    if entry.file_type().is_file() {
        // ...
    }
}
```

### 4.7 흔한 실수

- **큰 파일을 `read_to_string`으로 통째로 읽는 것.** 로그 파일은 매우 클 수 있습니다. 스트리밍으로 처리하시기 바랍니다.
- **`BufWriter`의 `flush()`를 생략하는 것.** `BufWriter`가 `Drop`될 때도 flush하지만, 그때 발생한 오류는 조용히 버려집니다. 디스크가 가득 찬 상황을 놓치게 됩니다.
- **데이터와 메시지를 같은 스트림에 쓰는 것.** "처리 완료" 같은 메시지를 표준 출력에 쓰면 파이프로 연결된 다음 프로그램이 이를 데이터로 받습니다.
- **줄마다 새 `String`을 할당하는 것.** `lines()`는 편하지만 매번 할당합니다. 성능이 중요하면 버퍼를 재사용하시기 바랍니다(11장).
- **Windows 줄바꿈을 고려하지 않는 것.** `\r\n`으로 끝나는 줄을 `read_until(b'\n')`으로 읽으면 끝에 `\r`이 남습니다. 비교 전에 잘라 내야 합니다.

---

## 5장. 비동기와 병렬 처리(tokio, rayon)

### 5.1 무엇을 언제 쓰는가

다른 언어에서 "동시성"이라고 뭉뚱그려 부르던 것을 Rust에서는 목적에 따라 나눠 생각하는 편이 좋습니다.

- **CPU 집약적인 작업을 여러 코어에 나누는 것**(여러 파일 파싱, 해시 계산, 압축): `rayon`의 데이터 병렬성이 적합합니다.
- **대기 시간이 긴 I/O를 많이 겹치는 것**(수백 개의 HTTP 요청, 소켓): `tokio` 같은 비동기 런타임이 적합합니다.
- **몇 개의 작업을 단순히 동시에 돌리는 것**: 표준 라이브러리의 `std::thread::scope`로 충분한 경우가 많습니다.

로컬 파일을 읽는 CLI에 tokio를 도입하는 것은 대체로 과합니다. 운영체제의 일반 파일 I/O는 대부분 블로킹이며, tokio의 파일 API도 내부적으로 블로킹 스레드 풀을 사용합니다. 비동기는 "네트워크가 주된 병목일 때" 도입하시기 바랍니다.

### 5.2 rayon으로 파일 병렬 처리

`rayon`은 이터레이터의 `iter()`를 `par_iter()`로 바꾸는 것만으로 작업을 스레드 풀에 분배합니다.

```rust
use std::path::{Path, PathBuf};

use rayon::prelude::*;
use regex::bytes::Regex;

pub struct FileResult {
    pub path: PathBuf,
    pub matches: anyhow::Result<usize>,
}

pub fn count_all(paths: &[PathBuf], re: &Regex, jobs: usize) -> anyhow::Result<Vec<FileResult>> {
    let pool = rayon::ThreadPoolBuilder::new().num_threads(jobs).build()?;

    let results = pool.install(|| {
        paths
            .par_iter()
            .map(|path| FileResult {
                path: path.clone(),
                matches: count_in_file(path, re),
            })
            .collect::<Vec<_>>() // 인덱스 기반 병렬 이터레이터의 collect는 입력 순서를 유지합니다
    });
    Ok(results)
}

fn count_in_file(path: &Path, re: &Regex) -> anyhow::Result<usize> {
    let reader = crate::input::open_input(path)?;
    let mut sink = std::io::sink();
    Ok(crate::search::scan_bytes(reader, re, &mut sink)?)
}
```

결과를 모은 뒤 메인 스레드에서 순서대로 출력하는 점이 중요합니다. 작업 스레드에서 직접 표준 출력에 쓰면 출력 순서가 매번 달라지고, 줄이 섞일 수도 있습니다. 결과를 모두 메모리에 모으기 부담스럽다면 채널(`std::sync::mpsc` 또는 `crossbeam-channel`)로 결과를 출력 전담 스레드에 보내는 구조를 쓰시기 바랍니다.

`regex::Regex`는 여러 스레드에서 공유해도 안전합니다(`Sync`). 다만 매우 높은 병렬도에서 내부 캐시 경합이 생길 수 있다는 논의가 있으므로, 성능 문제가 의심되면 측정해 보시기 바랍니다(구체적인 영향은 확인 필요).

### 5.3 tokio로 네트워크 작업

`logscan`에 원격 로그 수집 기능(`fetch`)을 추가한다고 가정해 보겠습니다. 다른 하위 명령은 동기 코드이므로, 전체 `main`을 `#[tokio::main]`으로 바꾸기보다 해당 명령에서만 런타임을 만드는 방법이 있습니다.

```rust
pub fn fetch_command(urls: Vec<String>, limit: usize) -> anyhow::Result<()> {
    let runtime = tokio::runtime::Builder::new_multi_thread()
        .enable_all()
        .build()?;
    runtime.block_on(fetch_all(urls, limit))
}
```

동시 요청 수는 반드시 제한해야 합니다. URL이 만 개라고 만 개의 연결을 동시에 열면 상대 서버나 로컬의 파일 디스크립터 한도에 부딪힙니다.

```rust
use std::sync::Arc;

use anyhow::Context;
use tokio::sync::Semaphore;
use tokio::task::JoinSet;

async fn fetch_all(urls: Vec<String>, limit: usize) -> anyhow::Result<()> {
    let client = reqwest::Client::new();
    let semaphore = Arc::new(Semaphore::new(limit));
    let mut tasks = JoinSet::new();

    for url in urls {
        let permit = semaphore.clone().acquire_owned().await?;
        let client = client.clone();
        tasks.spawn(async move {
            let _permit = permit; // 작업이 끝나면 자동으로 반환됩니다
            let body = client
                .get(&url)
                .send()
                .await?
                .error_for_status()?
                .text()
                .await
                .with_context(|| format!("응답 본문을 읽을 수 없습니다: {url}"))?;
            anyhow::Ok((url, body.len()))
        });
    }

    while let Some(joined) = tasks.join_next().await {
        match joined? {
            Ok((url, len)) => println!("{url}\t{len}"),
            Err(err) => eprintln!("logscan: 경고: {err:#}"),
        }
    }
    Ok(())
}
```

`join_next()`는 `Result<T, JoinError>`를 돌려주며, 여기서 `T`는 작업 자체의 `Result`입니다. 바깥 오류는 작업이 패닉했거나 취소된 경우이고, 안쪽 오류는 작업이 반환한 실패입니다. 두 층을 구분해서 처리해야 합니다.

### 5.4 취소와 Ctrl-C

긴 작업 도중 사용자가 Ctrl-C를 누르면, 임시 파일을 정리하고 지금까지의 결과를 저장한 뒤 종료하고 싶을 수 있습니다. 비동기 코드에서는 `tokio::select!`로 처리합니다.

```rust
let outcome = tokio::select! {
    result = fetch_all(urls, limit) => result.map(|_| false),
    _ = tokio::signal::ctrl_c() => {
        eprintln!("logscan: 중단 요청을 받았습니다. 정리 후 종료합니다.");
        Ok(true) // 호출자가 정리 작업 후 종료 코드 130을 반환합니다
    }
};
```

`select!`에서 선택되지 않은 쪽의 퓨처는 드롭되어 취소됩니다. 진행 중이던 작업이 중간 상태로 남지 않도록 설계해야 합니다. 동기 코드에서는 `ctrlc` 크레이트로 `AtomicBool` 플래그를 세우고, 작업 루프가 주기적으로 그 플래그를 확인하는 방식이 단순하고 안전합니다. 어느 경우든 `std::process::exit`를 바로 호출하면 `Drop`이 실행되지 않으므로, 정리 작업이 필요하다면 정상 반환 경로로 빠져나오도록 설계하시기 바랍니다.

### 5.5 흔한 실수

- **비동기 함수 안에서 블로킹 작업을 하는 것.** `std::fs::read`, 무거운 계산, `std::thread::sleep`을 비동기 작업 안에서 호출하면 런타임의 작업자 스레드를 막아 다른 작업이 멈춥니다. `tokio::task::spawn_blocking`으로 옮기시기 바랍니다.
- **`std::sync::Mutex` 잠금을 `.await` 너머로 들고 있는 것.** 교착 상태나 컴파일 오류(`Send`가 아님)의 원인이 됩니다. 잠금 범위를 최소화하거나, 정말 필요할 때만 `tokio::sync::Mutex`를 쓰시기 바랍니다.
- **동시성 제한 없이 작업을 무한히 생성하는 것.** 세마포어나 `buffer_unordered` 등으로 상한을 두시기 바랍니다.
- **rayon과 tokio를 무분별하게 섞는 것.** 비동기 작업 안에서 rayon의 블로킹 병렬 연산을 직접 호출하면 런타임 스레드가 막힙니다. `spawn_blocking` 안에서 호출하거나 채널로 연결하시기 바랍니다.
- **병렬화하면 무조건 빨라진다고 가정하는 것.** 디스크 하나에서 작은 파일을 읽는 작업은 I/O에 묶여 있어 병렬화 효과가 적을 수 있습니다. 반드시 측정하시기 바랍니다(11장).

---

## 6장. 로깅과 진단

### 6.1 출력의 세 종류를 구분하기

CLI의 출력은 세 종류로 나뉩니다.

1. **결과 데이터**: 표준 출력으로 보냅니다. 다른 프로그램이 읽을 수 있어야 합니다.
2. **사용자에게 보내는 메시지**(경고, 진행 상황, 오류): 표준 오류로 보냅니다.
3. **개발자용 진단 로그**: 표준 오류(또는 파일)로 보내며, 기본적으로는 꺼 두고 `-v`나 환경 변수로 켭니다.

이 셋을 섞지 않는 것이 CLI 품질의 기본입니다.

### 6.2 tracing 설정

Rust의 로깅 생태계에는 오래된 `log` 파사드와, 구조화된 로깅과 스팬(span)을 지원하는 `tracing`이 있습니다. 새 프로젝트라면 `tracing`을 권장합니다. 의존성이 `log` 크레이트로 남긴 로그도 `tracing`으로 함께 수집할 수 있습니다(브리지 설정과 기본 활성 여부는 `tracing-subscriber` 문서 확인 필요).

```bash
cargo add tracing
cargo add tracing-subscriber --features env-filter
```

```rust
// src/logging.rs
use tracing_subscriber::EnvFilter;

pub fn init(verbose: u8, quiet: bool) {
    let level = if quiet {
        "error"
    } else {
        match verbose {
            0 => "warn",
            1 => "info",
            2 => "debug",
            _ => "trace",
        }
    };

    // LOGSCAN_LOG 환경 변수가 있으면 그것이 우선합니다.
    // 예: LOGSCAN_LOG=logscan=debug,reqwest=info
    let filter = EnvFilter::try_from_env("LOGSCAN_LOG")
        .unwrap_or_else(|_| EnvFilter::new(format!("logscan={level}")));

    tracing_subscriber::fmt()
        .with_env_filter(filter)
        .with_writer(std::io::stderr)
        .with_target(verbose >= 2)
        .without_time() // 대화형 CLI에서는 시각 정보가 보통 불필요합니다
        .init();
}
```

`-v` 횟수와 환경 변수를 모두 지원하면, 일반 사용자는 `-v`로 간단히, 개발자는 환경 변수로 모듈 단위까지 세밀하게 조절할 수 있습니다.

### 6.3 스팬으로 문맥 남기기

`#[tracing::instrument]`를 함수에 붙이면 함수 인자가 스팬 필드로 기록되고, 그 안에서 발생한 로그에 문맥이 자동으로 붙습니다.

```rust
use std::path::Path;

use regex::bytes::Regex;
use tracing::{debug, instrument, warn};

#[instrument(skip(re), fields(path = %path.display()))]
fn count_in_file(path: &Path, re: &Regex) -> anyhow::Result<usize> {
    debug!("파일 처리 시작");
    let n = 0; // 실제 처리 생략
    if n == 0 {
        warn!("일치하는 줄이 없습니다");
    }
    Ok(n)
}
```

`skip`으로 로그에 남기지 않을 인자를 지정할 수 있습니다. 큰 데이터나 비밀 값은 반드시 제외하시기 바랍니다.

### 6.4 진단 명령 제공

사용자가 버그를 보고할 때 필요한 정보를 한 번에 출력하는 명령을 두면 지원 비용이 크게 줄어듭니다. 흔히 `doctor` 하위 명령이나 `--version --verbose` 형태로 제공합니다.

```rust
pub fn print_diagnostics(config_path: Option<&std::path::Path>) {
    println!("logscan {}", env!("CARGO_PKG_VERSION"));
    println!("커밋: {}", option_env!("LOGSCAN_GIT_HASH").unwrap_or("알 수 없음"));
    println!("플랫폼: {}-{}", std::env::consts::OS, std::env::consts::ARCH);
    match config_path {
        Some(p) => println!("설정 파일: {} (존재: {})", p.display(), p.exists()),
        None => println!("설정 파일: 지정되지 않음"),
    }
    println!("NO_COLOR 설정됨: {}", std::env::var_os("NO_COLOR").is_some());
}
```

이 경우에는 진단 정보 자체가 명령의 "결과"이므로 표준 출력에 씁니다. `LOGSCAN_GIT_HASH`는 빌드 스크립트(`build.rs`)나 CI에서 컴파일 시점 환경 변수로 주입합니다(10장).

### 6.5 흔한 실수

- **로그를 표준 출력에 쓰는 것.** 구독자의 기본 출력 대상에 기대지 말고 `with_writer(std::io::stderr)`를 명시하시기 바랍니다.
- **디버깅용 `eprintln!`/`dbg!`을 남겨 두는 것.** clippy의 `dbg_macro` 같은 린트를 CI에서 켜 두면 잡을 수 있습니다.
- **토큰, 비밀번호, 개인정보를 로그에 남기는 것.** `#[instrument]`는 기본적으로 모든 인자를 기록하므로 특히 주의해야 합니다.
- **사용자 메시지를 로그 레벨에 의존하는 것.** "3개 파일에서 12건 발견" 같은 요약은 로그가 아니라 사용자 메시지입니다. `-q`로만 끌 수 있게 하고, 로그 필터에 따라 사라지지 않게 하시기 바랍니다.
- **로그 초기화를 두 번 하는 것.** `init()`은 전역 구독자를 설정하므로 두 번 호출하면 패닉합니다. 테스트에서 여러 번 초기화할 수 있다면 `try_init()`을 쓰시기 바랍니다.

---

## 7장. 테스트(단위, 통합, 스냅샷)

### 7.1 테스트 피라미드

CLI 테스트는 세 층으로 나누면 관리하기 쉽습니다.

- **단위 테스트**: `src/` 안의 함수를 직접 호출합니다. 빠르고 많이 씁니다.
- **통합 테스트**: `tests/` 디렉터리에서 실제로 빌드된 실행 파일을 실행하고, 종료 코드와 표준 출력/오류를 검사합니다.
- **스냅샷 테스트**: 도움말, 오류 메시지, JSON 출력처럼 "모양 전체"가 중요한 출력을 파일로 저장해 두고 바뀌었는지 비교합니다.

### 7.2 단위 테스트

4장에서 출력 대상을 `impl Write`로 받도록 만든 덕분에, 단위 테스트는 메모리 버퍼만으로 작성할 수 있습니다.

```rust
// src/search.rs 하단
#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Cursor;

    #[test]
    fn prints_only_matching_lines() {
        let input = Cursor::new(b"INFO start\nERROR boom\nINFO done\n".to_vec());
        let re = Regex::new("ERROR").unwrap();
        let mut out = Vec::new();

        let n = scan_bytes(input, &re, &mut out).unwrap();

        assert_eq!(n, 1);
        assert_eq!(out, b"ERROR boom\n");
    }

    #[test]
    fn handles_invalid_utf8() {
        let input = Cursor::new(b"ERROR \xff\xfe broken\n".to_vec());
        let re = Regex::new("ERROR").unwrap();
        let mut out = Vec::new();
        assert_eq!(scan_bytes(input, &re, &mut out).unwrap(), 1);
    }

    #[test]
    fn last_line_without_newline_is_processed() {
        let input = Cursor::new(b"ERROR tail".to_vec());
        let re = Regex::new("ERROR").unwrap();
        let mut out = Vec::new();
        assert_eq!(scan_bytes(input, &re, &mut out).unwrap(), 1);
    }
}
```

테스트 코드에서는 `unwrap()`을 써도 괜찮습니다. 실패하면 테스트가 실패하는 것이 원하는 동작이기 때문입니다. 마지막 테스트처럼 "파일 끝에 줄바꿈이 없는 경우", "빈 입력", "매우 긴 줄" 같은 경계 조건을 꼭 포함하시기 바랍니다.

### 7.3 통합 테스트: assert_cmd

`assert_cmd`는 Cargo가 빌드한 바이너리를 찾아 실행하고, 결과를 검사하는 편의 기능을 제공합니다. `predicates`와 함께 쓰면 표현력이 좋아집니다.

```rust
// tests/cli.rs
use assert_cmd::Command;
use predicates::prelude::*;

fn logscan() -> Command {
    // 바이너리를 찾는 API는 버전에 따라 바뀔 수 있습니다(cargo_bin 함수/매크로 형태는 확인 필요).
    let mut cmd = Command::cargo_bin("logscan").unwrap();
    // 개발자 환경의 설정이 테스트에 섞이지 않도록 격리합니다.
    cmd.env_remove("LOGSCAN_CONFIG")
        .env_remove("LOGSCAN_LOG")
        .env("NO_COLOR", "1");
    cmd
}

#[test]
fn finds_matches_in_file() -> Result<(), Box<dyn std::error::Error>> {
    let dir = tempfile::tempdir()?;
    let file = dir.path().join("app.log");
    std::fs::write(&file, "INFO start\nERROR boom\nINFO done\n")?;

    logscan()
        .args(["search", "ERROR"])
        .arg(&file)
        .assert()
        .success()
        .stdout(predicate::str::contains("ERROR boom"))
        .stdout(predicate::str::contains("INFO").not());
    Ok(())
}

#[test]
fn exit_code_1_when_no_match() {
    logscan()
        .args(["search", "FATAL", "-"])
        .write_stdin("INFO only\n")
        .assert()
        .code(1)
        .stdout(predicate::str::is_empty());
}

#[test]
fn missing_file_reports_path_and_exit_code() {
    logscan()
        .args(["search", "ERROR", "/no/such/file.log"])
        .assert()
        .code(66)
        .stderr(predicate::str::contains("/no/such/file.log"));
}

#[test]
fn invalid_flag_is_usage_error() {
    logscan().arg("--no-such-flag").assert().code(2);
}
```

종료 코드를 테스트에 고정해 두면, 3장에서 정한 "종료 코드는 공개 API"라는 약속을 실수로 깨는 일을 막을 수 있습니다.

### 7.4 스냅샷 테스트: insta

도움말 출력이나 JSON 출력을 문자열 비교로 검사하면 테스트 코드가 금세 지저분해집니다. `insta`는 출력을 스냅샷 파일로 저장하고, 바뀌면 차이를 보여 줍니다.

```rust
#[test]
fn help_output_is_stable() {
    let output = logscan().arg("--help").output().unwrap();
    insta::assert_snapshot!(String::from_utf8_lossy(&output.stdout));
}

#[test]
fn json_output_shape() {
    let output = logscan()
        .args(["stats", "--format", "json", "-"])
        .write_stdin("INFO a\nERROR b\nERROR c\n")
        .output()
        .unwrap();
    insta::assert_snapshot!(String::from_utf8_lossy(&output.stdout));
}
```

처음 실행하면 새 스냅샷이 생성되고, `cargo insta review` 명령(별도 설치하는 `cargo-insta` 도구)으로 내용을 확인한 뒤 승인합니다. 스냅샷 파일은 저장소에 커밋하며, 코드 리뷰에서 "출력이 이렇게 바뀌었다"는 사실이 차이(diff)로 드러나는 것이 큰 장점입니다.

출력에 임시 경로, 시각, 소요 시간처럼 매번 바뀌는 값이 들어 있다면 insta의 필터 기능으로 치환해야 합니다(`insta::with_settings!`와 `filters` 사용법은 문서 확인 필요). 명령과 기대 출력을 파일로 함께 관리하는 `trycmd`도 CLI 문서 예제를 테스트로 만들 때 유용합니다.

### 7.5 흔한 실수

- **개발자의 실제 설정 파일에 의존하는 테스트.** 로컬에서는 통과하고 CI에서는 실패합니다. 환경 변수와 홈 디렉터리를 격리하시기 바랍니다.
- **고정된 경로의 임시 파일을 공유하는 것.** Rust 테스트는 기본적으로 병렬로 실행됩니다. `tempfile::tempdir()`로 테스트마다 별도 디렉터리를 쓰시기 바랍니다.
- **테스트 안에서 `std::env::set_var`로 전역 환경을 바꾸는 것.** 병렬 테스트끼리 간섭합니다. 최근 에디션에서는 이 함수가 `unsafe`로 바뀌었습니다(적용 에디션은 확인 필요). 자식 프로세스에만 `Command::env`로 전달하시기 바랍니다.
- **색상 코드가 섞인 출력을 비교하는 것.** 테스트에서는 `NO_COLOR`를 설정하거나 `--color never`를 명시하시기 바랍니다.
- **스냅샷을 검토 없이 일괄 승인하는 것.** 의도하지 않은 출력 변경을 놓치게 됩니다.

---

## 8장. 터미널 UI와 색상, 진행 표시

### 8.1 색상을 켤지 결정하기

색상은 사람에게는 도움이 되지만, 파이프나 파일로 보낼 때는 이스케이프 코드가 데이터를 오염시킵니다. 일반적인 결정 규칙은 다음과 같습니다.

1. `--color always`/`never`가 지정되면 그대로 따릅니다.
2. `NO_COLOR` 환경 변수가 비어 있지 않은 값으로 설정되어 있으면 끕니다.
3. 출력 대상이 터미널이 아니면 끕니다.
4. 그 외에는 켭니다.

`CLICOLOR_FORCE` 같은 다른 관례도 있으며, 어디까지 지원할지는 문서에 명시하시기 바랍니다.

```rust
use std::io::IsTerminal;

use crate::cli::ColorWhen;

pub fn should_color(choice: ColorWhen, stream_is_tty: bool) -> bool {
    match choice {
        ColorWhen::Always => true,
        ColorWhen::Never => false,
        ColorWhen::Auto => {
            let no_color = std::env::var_os("NO_COLOR").is_some_and(|v| !v.is_empty());
            !no_color && stream_is_tty
        }
    }
}

// 사용 예: 표준 출력용과 표준 오류용 판단을 따로 합니다.
let color_stdout = should_color(cli.color, std::io::stdout().is_terminal());
let color_stderr = should_color(cli.color, std::io::stderr().is_terminal());
```

실제 색칠에는 `owo-colors`, `anstyle`/`anstream`, `console` 등 여러 크레이트가 있습니다. `anstream`은 출력 대상에 따라 이스케이프 코드를 자동으로 제거하거나 오래된 Windows 콘솔에 맞게 변환해 줍니다. 다음은 일치 부분을 강조하는 예입니다.

```rust
use std::io::{self, Write};

use owo_colors::OwoColorize;

pub fn write_highlighted(out: &mut impl Write, line: &str, re: &regex::Regex, color: bool) -> io::Result<()> {
    if !color {
        return writeln!(out, "{line}");
    }
    let mut last = 0;
    for m in re.find_iter(line) {
        write!(out, "{}", &line[last..m.start()])?;
        write!(out, "{}", m.as_str().red().bold())?;
        last = m.end();
    }
    writeln!(out, "{}", &line[last..])
}
```

### 8.2 진행 표시

오래 걸리는 작업에는 진행 표시가 필요합니다. `indicatif`가 널리 쓰입니다. 진행 표시는 **표준 오류**에 그려야 하고, 표준 오류가 터미널이 아니면 숨겨야 합니다.

```rust
use std::io::IsTerminal;

use indicatif::{ProgressBar, ProgressStyle};

pub fn make_progress(total: u64, quiet: bool) -> anyhow::Result<ProgressBar> {
    if quiet || !std::io::stderr().is_terminal() {
        return Ok(ProgressBar::hidden());
    }
    let pb = ProgressBar::new(total);
    pb.set_style(
        ProgressStyle::with_template("{spinner} [{elapsed_precise}] {bar:30} {pos}/{len} {msg}")?
            .progress_chars("=>-"),
    );
    Ok(pb)
}

// 사용
let pb = make_progress(paths.len() as u64, cli.quiet)?;
for path in &paths {
    pb.set_message(path.display().to_string());
    // ... 처리 ...
    pb.inc(1);
}
pb.finish_and_clear();
```

진행 표시줄이 그려지는 도중에 로그나 경고를 `eprintln!`으로 출력하면 화면이 깨집니다. `pb.println()`이나 `pb.suspend(|| ...)`를 쓰시기 바랍니다. `tracing`과 함께 쓴다면 둘을 연결해 주는 크레이트(예: `tracing-indicatif`, 호환 버전은 확인 필요)를 고려할 수 있습니다. 또한 rayon 작업자 스레드에서 `pb.inc(1)`을 호출해도 안전합니다. `ProgressBar`는 내부적으로 `Arc`로 공유되며 `clone`해서 넘길 수 있습니다.

### 8.3 대화형 입력

확인 질문("정말 삭제하시겠습니까?")이나 선택 메뉴에는 `dialoguer`, `inquire` 같은 크레이트가 있습니다. 대화형 입력을 쓸 때는 반드시 **비대화형 경로**를 함께 제공해야 합니다.

```rust
use std::io::IsTerminal;

fn confirm_delete(yes_flag: bool) -> anyhow::Result<bool> {
    if yes_flag {
        return Ok(true);
    }
    if !std::io::stdin().is_terminal() {
        anyhow::bail!("확인이 필요한 작업입니다. 비대화형 환경에서는 --yes를 지정하십시오.");
    }
    Ok(dialoguer::Confirm::new()
        .with_prompt("오래된 로그를 삭제하시겠습니까?")
        .default(false)
        .interact()?)
}
```

### 8.4 전체 화면 TUI

대시보드처럼 화면 전체를 쓰는 인터페이스가 필요하다면 `ratatui`와 `crossterm` 조합이 일반적입니다. 이때 가장 중요한 것은 **어떤 경우에도 터미널 상태를 복원하는 것**입니다. raw 모드와 대체 화면(alternate screen)을 켠 채로 패닉하면 사용자의 터미널이 망가집니다. 패닉 훅에서 터미널을 복원하고, `panic = "abort"` 설정이 이 복원을 막지 않는지 확인하시기 바랍니다.

### 8.5 한글과 표시 폭

표 형식으로 출력할 때 `str::len()`은 바이트 수, `chars().count()`는 문자 수를 돌려줍니다. 그러나 터미널에서 한글은 보통 한 글자가 두 칸을 차지하므로 둘 다 정렬에 맞지 않습니다. 표시 폭은 `unicode-width` 크레이트로 계산하시기 바랍니다. 표 출력 크레이트(`comfy-table`, `tabled` 등)가 이 문제를 처리하는지도 확인이 필요합니다.

### 8.6 흔한 실수

- **파이프로 보낼 때도 색상 코드를 출력하는 것.** `logscan ... | grep`이 이스케이프 코드 때문에 예상대로 동작하지 않습니다.
- **표준 출력이 터미널인지로 표준 오류의 색상을 결정하는 것.** 두 스트림은 각각 판단해야 합니다.
- **CI 로그에 진행 표시줄이 수천 줄 찍히는 것.** 터미널이 아니면 숨기시기 바랍니다.
- **색상만으로 의미를 전달하는 것.** 색약 사용자나 `NO_COLOR` 사용자는 정보를 잃습니다. `ERROR`, `WARN` 같은 텍스트 표시를 함께 쓰시기 바랍니다.
- **`--yes` 없는 확인 질문.** 스크립트와 CI에서 도구가 영원히 멈춥니다.

---

## 9장. 외부 프로세스 호출과 서명된 업데이트

### 9.1 std::process::Command 기본

다른 프로그램을 실행할 때는 `std::process::Command`를 씁니다. 셸을 거치지 않고 프로그램과 인자를 **분리해서** 전달하는 것이 핵심입니다.

```rust
use std::path::Path;
use std::process::{Command, Stdio};

use anyhow::{bail, Context};

pub fn current_commit(repo: &Path) -> anyhow::Result<String> {
    let output = Command::new("git")
        .args(["rev-parse", "HEAD"])
        .current_dir(repo)
        .stdin(Stdio::null())
        .output()
        .context("git을 실행할 수 없습니다. git이 설치되어 있고 PATH에 있는지 확인하십시오")?;

    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr);
        bail!("git rev-parse가 실패했습니다 ({}): {}", output.status, stderr.trim());
    }
    let hash = String::from_utf8(output.stdout).context("git 출력이 UTF-8이 아닙니다")?;
    Ok(hash.trim().to_owned())
}
```

`output()`은 프로세스가 끝날 때까지 기다리며 표준 출력과 표준 오류를 모두 메모리에 모읍니다. 출력이 크거나 실시간으로 보여 줘야 한다면 `spawn()`으로 띄우고 `Stdio::piped()`로 받은 스트림을 읽어야 합니다.

```rust
use std::io::{BufRead, BufReader};

let mut child = Command::new("journalctl")
    .args(["-f", "-o", "cat"])
    .stdout(Stdio::piped())
    .stderr(Stdio::inherit()) // 표준 오류는 사용자에게 그대로 보여 줍니다
    .spawn()
    .context("journalctl을 실행할 수 없습니다")?;

let stdout = child.stdout.take().expect("stdout을 piped로 설정했습니다");
for line in BufReader::new(stdout).lines() {
    let line = line?;
    // ... 처리 ...
}
let status = child.wait()?;
```

### 9.2 외부 프로세스 호출의 함정

- **셸을 통한 실행 금지.** `Command::new("sh").arg("-c").arg(format!("grep {pattern} {file}"))`처럼 사용자 입력을 셸 문자열에 끼워 넣으면 명령 주입 취약점이 됩니다.
- **옵션 주입.** 사용자가 준 값이 `-`로 시작하면 외부 프로그램이 옵션으로 해석할 수 있습니다. 많은 프로그램이 지원하는 `--` 구분자를 값 앞에 넣으시기 바랍니다(`git log -- <path>`).
- **Windows의 배치 파일.** Windows에서 `.bat`/`.cmd` 파일을 실행할 때 인자 이스케이프 문제로 명령 주입이 가능했던 취약점이 보고되어 Rust 표준 라이브러리에서 수정된 바 있습니다(수정된 Rust 버전은 확인 필요). 최신 안정 버전 도구 체인을 쓰고, 신뢰할 수 없는 인자를 배치 파일에 넘기지 않는 것이 안전합니다.
- **교착 상태.** 표준 출력과 표준 오류를 모두 `piped()`로 받고 한쪽만 먼저 끝까지 읽으면, 다른 쪽 파이프 버퍼가 가득 차서 자식 프로세스가 멈출 수 있습니다. `output()`을 쓰거나, 두 스트림을 별도 스레드에서 읽으시기 바랍니다.
- **시간 제한.** 표준 라이브러리의 `wait()`에는 시간 제한이 없습니다. `wait-timeout` 크레이트를 쓰거나, 비동기 코드라면 `tokio::process::Command`와 `tokio::time::timeout`을 조합하시기 바랍니다.
- **시그널로 종료된 경우.** 유닉스에서 자식이 시그널로 죽으면 `status.code()`가 `None`입니다. `std::os::unix::process::ExitStatusExt::signal()`로 시그널 번호를 확인할 수 있습니다.

### 9.3 자동 업데이트를 넣을지 먼저 결정하기

CLI 도구에 "자기 자신을 업데이트하는" 기능을 넣으면 편리하지만, 업데이트 채널은 공격자에게 가장 매력적인 목표입니다. 업데이트 서버나 배포 저장소가 탈취되면 모든 사용자에게 악성 바이너리가 배포될 수 있습니다. 따라서 다음 원칙을 지켜야 합니다.

1. **HTTPS만으로는 부족합니다.** HTTPS는 전송 구간을 보호할 뿐, 서버에 올라간 파일 자체가 바뀌었는지는 알려 주지 않습니다.
2. **체크섬과 서명은 다릅니다.** 같은 서버에서 내려받은 SHA-256 체크섬은 전송 중 손상을 잡을 뿐, 공격자가 체크섬 파일까지 바꾸면 무력합니다. **바이너리에 내장된 공개 키로 서명을 검증**해야 합니다.
3. **다운그레이드를 막습니다.** 서명이 유효한 옛 버전(알려진 취약점이 있는 버전)으로 되돌리는 공격을 막기 위해, 현재 버전보다 낮은 버전은 거부합니다.
4. **원자적으로 교체합니다.** 내려받는 도중 실패해도 기존 실행 파일이 망가지지 않아야 합니다. Windows에서는 실행 중인 파일을 덮어쓸 수 없으므로 `self-replace` 같은 크레이트의 도움이 필요합니다.
5. **패키지 관리자로 설치한 경우에는 스스로 업데이트하지 않습니다.** Homebrew, apt, Scoop 등으로 설치된 바이너리를 직접 바꾸면 패키지 관리자의 상태와 어긋납니다. 이런 경우 "패키지 관리자로 업데이트하십시오"라고 안내만 합니다.
6. **사용자 동의를 받습니다.** 자동 확인은 끌 수 있어야 하고, CI 환경에서는 기본적으로 꺼 두는 편이 좋습니다.

### 9.4 서명 검증 구현

다음은 ed25519 서명을 검증하는 흐름입니다. 릴리스 과정에서 오프라인 비밀 키로 **매니페스트**(버전, 다운로드 URL, 파일 해시를 담은 JSON)에 서명하고, 클라이언트는 내장된 공개 키로 매니페스트를 검증한 뒤, 매니페스트에 적힌 해시로 실제 바이너리를 검증합니다.

```rust
use anyhow::{bail, Context};
use ed25519_dalek::{Signature, VerifyingKey};
use serde::Deserialize;
use sha2::{Digest, Sha256};

/// 빌드 시 포함하는 업데이트 서명용 공개 키 (예시 값이므로 실제 키로 교체해야 합니다)
const UPDATE_PUBLIC_KEY: [u8; 32] = [0u8; 32];

#[derive(Deserialize)]
pub struct Manifest {
    pub version: String,
    pub url: String,
    pub sha256: String,
}

pub fn verify_manifest(manifest_bytes: &[u8], signature_bytes: &[u8]) -> anyhow::Result<Manifest> {
    let key = VerifyingKey::from_bytes(&UPDATE_PUBLIC_KEY).context("내장 공개 키가 올바르지 않습니다")?;
    let signature = Signature::from_slice(signature_bytes).context("서명 형식이 올바르지 않습니다")?;
    key.verify_strict(manifest_bytes, &signature)
        .context("업데이트 매니페스트의 서명 검증에 실패했습니다")?;

    let manifest: Manifest = serde_json::from_slice(manifest_bytes)?;

    let current = semver::Version::parse(env!("CARGO_PKG_VERSION"))?;
    let offered = semver::Version::parse(&manifest.version)?;
    if offered <= current {
        bail!("제공된 버전({offered})이 현재 버전({current})보다 높지 않아 업데이트를 거부합니다");
    }
    Ok(manifest)
}

pub fn verify_artifact(manifest: &Manifest, artifact: &[u8]) -> anyhow::Result<()> {
    let actual = hex::encode(Sha256::digest(artifact));
    if !actual.eq_ignore_ascii_case(&manifest.sha256) {
        bail!("내려받은 파일의 해시가 매니페스트와 일치하지 않습니다");
    }
    Ok(())
}
```

검증 순서가 중요합니다. **서명 검증이 끝나기 전에는 매니페스트의 어떤 내용도 신뢰하지 않습니다.** 내려받은 파일은 검증이 끝날 때까지 실행 권한을 주지 않고 임시 위치에 둡니다.

직접 구현하는 대신 기존 도구를 쓰는 방법도 있습니다. `minisign` 형식의 서명을 검증하는 `minisign-verify` 크레이트, Sigstore/cosign 기반 서명, GitHub의 아티팩트 증명(attestation) 기능 등이 있습니다. 업데이트 기능을 제공하는 `self_update` 크레이트가 서명 검증을 어떤 방식으로 지원하는지는 확인 필요입니다. 규모가 큰 프로젝트라면 키 교체와 위임까지 다루는 TUF(The Update Framework) 같은 체계를 검토하시기 바랍니다.

키 관리도 설계의 일부입니다. 비밀 키는 CI 비밀 값이나 하드웨어 보안 모듈에 두고, 키가 유출되었을 때 교체하는 절차(새 공개 키를 포함한 버전을 기존 키로 서명해 배포하는 등)를 미리 정해 두시기 바랍니다.

### 9.5 흔한 실수

- **`sh -c`에 사용자 입력을 끼워 넣는 것.** 가장 흔하고 위험한 실수입니다.
- **자식 프로세스의 실패를 확인하지 않는 것.** `output()`은 자식이 실패해도 `Ok`를 반환합니다. `status.success()`를 반드시 확인하시기 바랍니다.
- **외부 프로그램이 없을 때의 오류 메시지를 다듬지 않는 것.** `NotFound` 오류를 "git이 설치되어 있지 않습니다"로 바꿔 주시기 바랍니다.
- **체크섬 파일만으로 업데이트를 "검증"하는 것.** 서명 없는 체크섬은 무결성 보장이 아닙니다.
- **업데이트 확인을 매번 동기적으로 수행하는 것.** 네트워크가 느리면 모든 명령이 느려집니다. 확인 주기를 두고, 결과를 캐시하고, 시간 제한을 짧게 두시기 바랍니다.

---

## 10장. 빌드와 크로스 컴파일과 배포

### 10.1 릴리스 프로파일 조정

`Cargo.toml`의 프로파일 설정으로 바이너리 크기와 성능을 조절할 수 있습니다.

```toml
[profile.release]
lto = "thin"         # 링크 시점 최적화. "fat"(true)은 더 느리게 빌드되지만 더 작고 빠를 수 있습니다
codegen-units = 1    # 최적화 기회를 늘리는 대신 빌드 시간이 늘어납니다
strip = true         # 디버그 심볼 제거로 크기 감소
# panic = "abort"    # 크기는 줄지만 3.5절의 주의 사항을 확인하십시오

# 배포 전용 프로파일을 따로 두면 일상 개발의 release 빌드는 빠르게 유지할 수 있습니다
[profile.dist]
inherits = "release"
lto = "fat"
```

`cargo build --profile dist`로 빌드합니다. 각 설정이 실제로 얼마나 효과가 있는지는 프로젝트마다 다르므로, 11장의 방법으로 측정해서 결정하시기 바랍니다.

### 10.2 버전 정보 포함하기

`env!("CARGO_PKG_VERSION")`으로 `Cargo.toml`의 버전을 넣을 수 있습니다. 커밋 해시나 빌드 날짜까지 넣으려면 `build.rs`를 씁니다.

```rust
// build.rs
use std::process::Command;

fn main() {
    let hash = Command::new("git")
        .args(["rev-parse", "--short", "HEAD"])
        .output()
        .ok()
        .filter(|o| o.status.success())
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_else(|| "unknown".into());
    println!("cargo:rustc-env=LOGSCAN_GIT_HASH={hash}");
    println!("cargo:rerun-if-changed=.git/HEAD");
}
```

git이 없는 환경(예: crates.io에서 받은 소스)에서도 빌드가 실패하지 않도록 기본값을 두었습니다. 이런 작업을 대신해 주는 `vergen` 같은 크레이트도 있습니다.

### 10.3 크로스 컴파일

Rust는 `rustup target add`로 다른 플랫폼용 표준 라이브러리를 설치할 수 있지만, **링커와 C 라이브러리**는 별도로 필요합니다. 대표적인 대상과 고려 사항은 다음과 같습니다.

| 대상 트리플 | 설명 | 주의점 |
|---|---|---|
| `x86_64-unknown-linux-gnu` | 일반 리눅스 | 빌드한 시스템의 glibc보다 오래된 시스템에서는 실행되지 않을 수 있습니다 |
| `x86_64-unknown-linux-musl` | 정적 링크 리눅스 | 배포가 쉽지만 메모리 할당 성능이 다를 수 있습니다(측정 필요) |
| `aarch64-unknown-linux-gnu` | ARM64 리눅스 | 교차 링커 필요 |
| `x86_64-apple-darwin`, `aarch64-apple-darwin` | macOS | 리눅스에서의 교차 빌드는 SDK 문제로 어렵습니다. macOS CI 러너 사용을 권장합니다 |
| `x86_64-pc-windows-msvc` | Windows | Windows 러너에서 빌드하는 것이 가장 단순합니다 |

교차 빌드를 돕는 도구로는 Docker 컨테이너 안에서 빌드하는 `cross`, Zig 툴체인을 링커로 쓰는 `cargo-zigbuild`가 있습니다. 특히 `cargo-zigbuild`는 대상 glibc 버전을 지정할 수 있어 오래된 리눅스 배포판 지원에 유용합니다(지정 문법은 문서 확인 필요).

```bash
rustup target add x86_64-unknown-linux-musl
cargo build --release --target x86_64-unknown-linux-musl

# cross 사용 시
cross build --release --target aarch64-unknown-linux-gnu
```

크로스 컴파일을 가장 자주 깨뜨리는 원인은 **C 라이브러리에 의존하는 크레이트**입니다. 대표적으로 OpenSSL이 그렇습니다. HTTP 클라이언트를 쓴다면 `rustls` 기반 TLS 기능을 선택하면 교차 빌드가 훨씬 쉬워집니다.

### 10.4 CI에서 릴리스 빌드

GitHub Actions의 매트릭스 빌드 예시입니다. 액션의 이름과 버전은 바뀔 수 있으므로 실제 사용 시 확인이 필요합니다.

```yaml
# .github/workflows/release.yml (개요)
name: release
on:
  push:
    tags: ["v*"]

jobs:
  build:
    strategy:
      matrix:
        include:
          - { os: ubuntu-latest,  target: x86_64-unknown-linux-musl }
          - { os: ubuntu-latest,  target: aarch64-unknown-linux-gnu, cross: true }
          - { os: macos-latest,   target: aarch64-apple-darwin }
          - { os: macos-latest,   target: x86_64-apple-darwin }
          - { os: windows-latest, target: x86_64-pc-windows-msvc }
    runs-on: ${{ matrix.os }}
    steps:
      - uses: actions/checkout@v4            # 버전 확인 필요
      - run: rustup target add ${{ matrix.target }}
      - run: cargo build --locked --profile dist --target ${{ matrix.target }}
      # 이후: 압축, SHA-256 체크섬 생성, 서명, 릴리스에 업로드
```

`--locked`는 `Cargo.lock`과 다른 의존성 해석이 필요하면 빌드를 실패시킵니다. 릴리스 빌드에서는 반드시 사용하시기 바랍니다.

이 과정을 직접 구성하는 대신, 설치 스크립트와 릴리스 워크플로까지 생성해 주는 `cargo-dist`(현재 프로젝트 명칭과 기능 범위는 확인 필요) 같은 도구를 쓰는 방법도 있습니다.

### 10.5 배포 경로

사용자층에 따라 여러 경로를 함께 제공하는 것이 일반적입니다.

- **`cargo install logscan`**: Rust 개발자에게 가장 쉽지만, 사용자 컴퓨터에서 소스를 빌드하므로 시간이 걸립니다. 문서에는 `cargo install --locked`를 안내하시기 바랍니다. 이 플래그가 없으면 잠금 파일을 무시하고 의존성을 새로 해석합니다.
- **`cargo binstall`**: 미리 빌드된 바이너리를 내려받아 설치합니다.
- **GitHub Releases**: 플랫폼별 압축 파일, 체크섬, 서명을 올립니다.
- **OS 패키지 관리자**: Homebrew tap, Scoop 버킷, winget, AUR, `.deb`(`cargo-deb`), `.rpm`(`cargo-generate-rpm`) 등이 있습니다.
- **컨테이너 이미지**: musl 정적 바이너리는 최소 이미지에 넣기 좋습니다.

패키지에는 2장에서 만든 셸 자동완성과 man 페이지를 함께 넣으시기 바랍니다. 이들을 생성하는 코드는 메인 바이너리에 넣기보다 `xtask` 패턴(작업용 별도 바이너리 크레이트)이나 숨겨진 하위 명령으로 분리하는 경우가 많습니다.

### 10.6 흔한 실수

- **최신 배포판에서 빌드한 glibc 바이너리를 "리눅스용"으로 배포하는 것.** 오래된 서버에서 `GLIBC_x.xx not found` 오류가 납니다. musl 빌드나 오래된 glibc 대상을 고려하시기 바랍니다.
- **`--locked` 없이 릴리스를 빌드하는 것.** 같은 태그로 다시 빌드해도 다른 바이너리가 나올 수 있습니다.
- **macOS 바이너리의 서명과 공증(notarization)을 고려하지 않는 것.** 브라우저로 내려받은 바이너리는 Gatekeeper에 막힐 수 있습니다. 정확한 요구 사항은 Apple 문서 확인이 필요합니다.
- **OpenSSL 같은 시스템 라이브러리 의존성을 늦게 발견하는 것.** 프로젝트 초기에 CI 매트릭스를 구성해 두면 일찍 발견할 수 있습니다.

---

## 11장. 성능 측정과 최적화

### 11.1 측정이 먼저입니다

Rust는 기본적으로 빠르지만, "Rust로 썼으니 빠르겠지"는 위험한 가정입니다. 반대로 근거 없이 `unsafe`나 복잡한 최적화를 넣는 것도 위험합니다. 항상 다음 순서를 따르시기 바랍니다.

1. 현실적인 입력으로 **전체 실행 시간**을 측정합니다.
2. **프로파일러**로 시간이 어디에 쓰이는지 확인합니다.
3. 병목만 고치고, 다시 측정합니다.

### 11.2 도구

- **hyperfine**: 명령 전체의 실행 시간을 여러 번 측정하고 통계를 보여 줍니다. 버전 간 비교나 다른 도구와의 비교에 좋습니다.
- **criterion** 또는 **divan**: 함수 단위의 마이크로 벤치마크 도구입니다.
- **cargo flamegraph**, **samply**, **perf**(리눅스), Instruments(macOS): CPU 시간이 쓰이는 위치를 시각화합니다.
- **cargo build --timings**: 컴파일 시간의 병목을 보여 줍니다.
- **cargo-bloat**: 바이너리 크기를 차지하는 함수와 크레이트를 보여 줍니다.

```bash
cargo build --release
hyperfine --warmup 3 \
  'target/release/logscan search ERROR fixtures/big.log' \
  'grep -c ERROR fixtures/big.log'

# 캐시가 비어 있는 상태(cold cache)를 측정하려면 --prepare로 캐시를 비우는 명령을 지정합니다(권한 필요)
```

criterion 벤치마크 예시입니다.

```rust
// benches/scan.rs  (Cargo.toml에 [[bench]] name = "scan", harness = false 설정 필요)
use criterion::{criterion_group, criterion_main, Criterion};
use std::hint::black_box;

fn bench_scan(c: &mut Criterion) {
    let data = "INFO ok\nERROR fail\n".repeat(100_000);
    let re = regex::bytes::Regex::new("ERROR").unwrap();
    c.bench_function("scan_bytes", |b| {
        b.iter(|| {
            let mut sink = std::io::sink();
            logscan::search::scan_bytes(black_box(data.as_bytes()), &re, &mut sink).unwrap()
        })
    });
}

criterion_group!(benches, bench_scan);
criterion_main!(benches);
```

`&[u8]`은 `BufRead`를 구현하므로 파일 없이 메모리에서 바로 측정할 수 있습니다.

### 11.3 CLI에서 자주 효과를 보는 최적화

1. **출력 버퍼링과 잠금**: 4.2절의 `BufWriter` + `lock()`입니다. 출력이 많은 도구에서 가장 먼저 확인할 항목입니다.
2. **할당 줄이기**: 루프 안에서 `String`을 새로 만들지 말고 버퍼를 `clear()`해서 재사용합니다(4.4절). 불필요한 `clone()`, `to_string()`, `format!`을 찾아보시기 바랍니다.
3. **정규식은 한 번만 컴파일**: 루프 안에서 `Regex::new`를 호출하면 매우 느립니다. 여러 패턴은 `RegexSet`으로 묶을 수 있습니다.
4. **빠른 경로 먼저**: 리터럴 검색은 `memchr`/`memmem`이 빠릅니다. 다만 `regex` 크레이트가 내부적으로 리터럴 최적화를 이미 수행하는 경우가 많으므로 측정 후 결정하시기 바랍니다.
5. **병렬화**: 파일이 여러 개라면 5장의 rayon이 효과적입니다.
6. **시작 시간**: 사용하지 않는 하위 명령을 위해 큰 설정을 읽거나 네트워크 클라이언트를 만들지 않도록 지연 초기화합니다.
7. **메모리 할당자 교체**: `mimalloc` 같은 할당자로 바꾸면 할당이 많은 작업에서 빨라지는 경우가 있습니다. 특히 musl 대상에서 차이가 날 수 있다고 알려져 있으나, 효과는 반드시 측정해야 합니다(구체적 수치는 확인 필요).
8. **메모리 맵**: `memmap2`로 큰 파일을 매핑하면 빠를 수 있지만, 다른 프로세스가 파일을 잘라 내면 정의되지 않은 동작이 생길 수 있어 `unsafe`가 필요합니다. 신중히 쓰시기 바랍니다.

### 11.4 흔한 실수

- **디버그 빌드로 측정하는 것.** `cargo run`의 기본값은 디버그 빌드입니다. 디버그 빌드는 릴리스 빌드보다 몇 배에서 수십 배 느릴 수 있습니다(배수는 코드에 따라 다름).
- **출력을 터미널로 보내면서 측정하는 것.** 터미널 렌더링 시간이 측정에 섞입니다. `> /dev/null`로 보내거나 hyperfine의 기본 동작을 활용하시기 바랍니다.
- **캐시 상태를 고려하지 않는 것.** 두 번째 실행부터는 파일이 페이지 캐시에 있어 훨씬 빠릅니다. 웜업과 콜드 측정을 구분하시기 바랍니다.
- **마이크로 벤치마크 결과를 전체 성능으로 착각하는 것.** 함수 하나가 두 배 빨라져도 전체 시간에서 차지하는 비중이 작으면 체감 효과가 없습니다.
- **측정 없이 `unsafe`를 도입하는 것.** 경계 검사 제거 같은 최적화는 효과가 미미한 경우가 많고, 안전성을 잃습니다.

---

## 12장. 보안과 의존성 관리

### 12.1 의존성은 곧 공격 표면입니다

Rust 프로젝트는 의존성을 쉽게 추가할 수 있는 만큼 의존성 트리가 빠르게 커집니다. 각 크레이트는 빌드 시점에 `build.rs`와 절차적 매크로로 **임의의 코드를 실행**할 수 있다는 점을 기억해야 합니다. 새 의존성을 추가할 때는 다음을 확인하시기 바랍니다.

- 이름이 정확한가(비슷한 이름의 타이포스쿼팅 크레이트 주의)
- 유지보수가 활발한가, 다운로드와 역의존성이 충분한가
- 정말 필요한가(표준 라이브러리나 이미 있는 의존성으로 해결되지 않는가)
- 기본 기능(default features)을 끄고 필요한 기능만 켤 수 있는가

```toml
[dependencies]
reqwest = { version = "확인 필요", default-features = false, features = ["rustls-tls", "json"] }
```

### 12.2 도구

```bash
cargo tree                 # 의존성 트리 확인
cargo tree -d              # 같은 크레이트의 여러 버전(중복) 확인
cargo audit                # RustSec 권고 데이터베이스와 대조해 알려진 취약점 확인
cargo deny check           # 취약점, 라이선스, 금지 크레이트, 출처를 정책으로 검사
```

`cargo-deny`의 설정 예시입니다. 설정 키는 버전에 따라 바뀌어 왔으므로 `cargo deny init`으로 생성된 템플릿을 기준으로 수정하시기 바랍니다.

```toml
# deny.toml (개요, 키 이름은 사용하는 cargo-deny 버전에서 확인 필요)
[advisories]
ignore = []                       # 무시할 권고는 사유와 함께 명시

[licenses]
allow = ["MIT", "Apache-2.0", "BSD-3-Clause", "Unicode-3.0"]

[bans]
multiple-versions = "warn"
deny = [{ name = "openssl-sys" }] # 크로스 컴파일을 위해 OpenSSL 금지

[sources]
unknown-registry = "deny"
unknown-git = "deny"
```

그 밖에 의존성 감사 결과를 조직 간에 공유하는 `cargo-vet`, 쓰지 않는 의존성을 찾는 `cargo-machete`/`cargo-udeps`, 바이너리 안에 의존성 목록을 넣어 배포 후에도 감사할 수 있게 하는 `cargo-auditable`이 있습니다.

### 12.3 CLI 고유의 보안 주의 사항

**비밀 값을 명령줄 인자로 받지 않습니다.** 명령줄 인자는 같은 시스템의 다른 사용자가 프로세스 목록(`ps`)으로 볼 수 있고, 셸 기록에도 남습니다. 토큰은 환경 변수, 파일, 표준 입력, 또는 운영체제 키체인(`keyring` 크레이트)으로 받으시기 바랍니다.

**비밀 파일은 권한을 제한해서 만듭니다.**

```rust
use std::fs::OpenOptions;
use std::io::Write;
use std::path::Path;

#[cfg(unix)]
pub fn write_secret(path: &Path, data: &[u8]) -> std::io::Result<()> {
    use std::os::unix::fs::OpenOptionsExt;
    let mut file = OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o600) // 소유자만 읽기/쓰기. 새로 만들 때만 적용됩니다
        .open(path)?;
    file.write_all(data)?;
    file.sync_all()
}
```

`mode`는 파일을 새로 만들 때만 적용되므로, 이미 넓은 권한으로 존재하는 파일이라면 권한을 따로 확인하고 고쳐야 합니다.

**경로 순회를 막습니다.** 압축 파일을 풀거나 원격에서 받은 이름으로 파일을 만들 때, `../../.ssh/authorized_keys` 같은 경로가 들어올 수 있습니다. 경로 구성 요소에 `..`나 절대 경로가 있는지 검사하시기 바랍니다.

```rust
use std::path::{Component, Path};

pub fn is_safe_relative(path: &Path) -> bool {
    path.components().all(|c| matches!(c, Component::Normal(_) | Component::CurDir))
}
```

**신뢰할 수 없는 텍스트를 터미널에 그대로 출력하지 않습니다.** 로그 파일에는 공격자가 넣은 터미널 이스케이프 시퀀스가 들어 있을 수 있고, 이는 화면을 조작하거나 일부 터미널에서 예상치 못한 동작을 일으킬 수 있습니다. 출력 대상이 터미널일 때는 제어 문자를 이스케이프하는 옵션을 고려하시기 바랍니다.

```rust
pub fn sanitize_for_terminal(s: &str) -> String {
    s.chars()
        .map(|c| if c.is_control() && c != '\t' { '\u{FFFD}' } else { c })
        .collect()
}
```

**임시 파일은 예측 가능한 이름으로 만들지 않습니다.** `/tmp/logscan.tmp` 같은 고정 이름은 심볼릭 링크 공격에 취약합니다. `tempfile` 크레이트를 쓰시기 바랍니다.

**정규식 입력**: Rust의 `regex` 크레이트는 역참조 같은 기능을 지원하지 않는 대신 입력 길이에 선형인 검색 시간을 보장하도록 설계되어 있어, 사용자 정규식으로 인한 서비스 거부 위험이 상대적으로 낮습니다. 다만 매우 큰 패턴의 컴파일 비용과 메모리 한도는 별도로 고려해야 합니다(`RegexBuilder::size_limit`).

**`unsafe` 최소화**: 애플리케이션 크레이트에서는 `#![forbid(unsafe_code)]`를 `main.rs`/`lib.rs` 상단에 두어 실수로 `unsafe`가 들어오는 것을 막을 수 있습니다.

### 12.4 흔한 실수

- **`cargo audit` 결과를 CI에서 경고로만 남기는 것.** 아무도 보지 않습니다. 실패로 처리하고, 예외는 사유와 함께 설정 파일에 기록하시기 바랍니다.
- **git 의존성을 브랜치 이름으로 지정하는 것.** 같은 설정으로 다른 코드가 빌드될 수 있습니다. 불가피하다면 커밋(`rev`)으로 고정하시기 바랍니다.
- **토큰을 `--token` 인자로 받는 것.** 셸 기록과 프로세스 목록에 노출됩니다.
- **오류 메시지에 비밀 값을 포함하는 것.** 연결 문자열이나 인증 헤더가 오류 문맥에 섞여 들어가지 않는지 확인하시기 바랍니다.
- **의존성 업데이트를 미루는 것.** 업데이트 간격이 길어질수록 한 번에 바뀌는 양이 커져 위험해집니다. 작고 자주 업데이트하시기 바랍니다.

---

## 13장. 유지보수와 릴리스 운영

### 13.1 CLI의 공개 API는 무엇인가

라이브러리의 공개 API가 함수 시그니처라면, CLI의 공개 API는 다음과 같습니다.

- 하위 명령, 옵션, 인자의 이름과 의미
- 기계가 읽는 출력 형식(`--format json`의 필드, 탭 구분 열의 순서)
- 종료 코드
- 설정 파일 형식과 환경 변수 이름

이 중 하나라도 호환되지 않게 바꾸면 사용자의 스크립트가 깨집니다. 시맨틱 버저닝(SemVer)을 CLI에 적용한다면, 위 항목의 호환되지 않는 변경은 메이저 버전 변경으로 취급하시기 바랍니다. 1.0 이전(`0.x`)이라도 변경 사항은 명확히 공지해야 합니다.

사람이 읽는 텍스트 출력은 바뀔 수 있다고 명시하고, 스크립트용으로는 안정적인 `--format json`을 권장하는 방식이 유지보수를 쉽게 합니다.

### 13.2 옵션을 폐기하는 절차

옵션 이름을 바꿀 때는 곧바로 지우지 말고 한동안 두 이름을 모두 받으면서 경고를 출력합니다.

```rust
#[derive(Debug, clap::Args)]
pub struct SearchArgs {
    /// 대소문자를 구분하지 않습니다
    #[arg(short = 'i', long, alias = "case-insensitive")]
    pub ignore_case: bool,

    /// (폐기 예정) --jobs를 사용하십시오
    #[arg(long = "threads", hide = true)]
    pub threads_deprecated: Option<usize>,

    #[arg(short = 'j', long)]
    pub jobs: Option<usize>,
}

impl SearchArgs {
    pub fn effective_jobs(&self) -> Option<usize> {
        if let Some(n) = self.threads_deprecated {
            eprintln!("logscan: 경고: --threads는 폐기 예정입니다. --jobs를 사용하십시오.");
            return self.jobs.or(Some(n));
        }
        self.jobs
    }
}
```

변경 이력(CHANGELOG)에 폐기 사실과 제거 예정 버전을 기록하고, 다음 메이저 버전에서 제거합니다.

### 13.3 MSRV 정책

라이브러리로도 쓰이거나 배포판 패키지로 빌드되는 도구라면 **지원하는 최소 Rust 버전(MSRV)** 을 정하고 `Cargo.toml`의 `rust-version`에 기록하시기 바랍니다. CI에서 해당 버전으로 빌드를 확인해야 실제로 지켜집니다. 최근 Cargo에는 `rust-version`을 고려해 의존성 버전을 고르는 리졸버 기능이 추가되었습니다(도입 버전과 활성화 조건은 확인 필요). MSRV를 올리는 것을 어떤 버전 변경으로 취급할지도 정책으로 정해 두시기 바랍니다.

### 13.4 CI 기본 구성

모든 풀 리퀘스트에서 최소한 다음을 실행하시기 바랍니다.

```yaml
# .github/workflows/ci.yml (개요)
jobs:
  check:
    strategy:
      matrix:
        os: [ubuntu-latest, macos-latest, windows-latest]
    runs-on: ${{ matrix.os }}
    steps:
      - uses: actions/checkout@v4                   # 버전 확인 필요
      - run: cargo fmt --all --check
      - run: cargo clippy --all-targets --locked -- -D warnings
      - run: cargo test --all-targets --locked
  audit:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: cargo install --locked cargo-deny       # 미리 빌드된 바이너리 설치 액션을 쓰면 더 빠릅니다
      - run: cargo deny check
```

세 운영체제에서 테스트하면 경로 구분자, 줄바꿈, 파일 권한, 대소문자 구분 같은 플랫폼 차이를 일찍 발견할 수 있습니다. 의존성 업데이트는 Dependabot이나 Renovate로 자동 PR을 받으면 12장의 "작고 자주" 원칙을 지키기 쉽습니다.

### 13.5 릴리스 자동화

수동 릴리스는 단계가 빠지기 쉽습니다. 다음과 같은 도구로 자동화할 수 있습니다.

- **release-plz**: 커밋 기록을 바탕으로 버전 증가와 변경 이력이 담긴 릴리스 PR을 만들고, 병합되면 태그와 crates.io 게시를 수행합니다.
- **cargo-release**: 로컬에서 버전 증가, 태그, 게시를 한 번에 수행합니다.
- **git-cliff**: 컨벤셔널 커밋(Conventional Commits) 형식의 메시지로 변경 이력을 생성합니다.

어떤 도구를 쓰든 릴리스 체크리스트를 문서로 남겨 두시기 바랍니다.

1. CI가 모든 플랫폼에서 통과했는지 확인합니다.
2. `cargo deny check`와 `cargo audit`이 통과했는지 확인합니다.
3. CHANGELOG에 호환되지 않는 변경, 폐기 예정 항목, 보안 수정이 구분되어 있는지 확인합니다.
4. 버전을 올리고 태그를 만듭니다.
5. 릴리스 워크플로가 바이너리, 체크섬, 서명을 올렸는지 확인합니다.
6. 패키지 관리자(Homebrew 등)의 정의를 갱신합니다.
7. 업데이트 매니페스트(9장)를 서명해서 게시합니다.
8. 설치 후 `logscan --version`으로 실제 배포물을 검증합니다.

### 13.6 사용자 지원

- 이슈 템플릿에 `logscan --version` 출력, 운영체제, 설치 방법, 재현 명령, `LOGSCAN_LOG=debug` 출력을 요청하시기 바랍니다. 6.4절의 진단 명령이 여기서 빛을 발합니다.
- 오류 메시지에는 가능하면 **다음에 할 일**을 함께 적습니다. "설정 파일 형식이 잘못되었습니다"보다 "3번째 줄의 `jobs` 값은 숫자여야 합니다"가 낫습니다.
- 보안 취약점 신고 경로(`SECURITY.md`)를 마련해 두시기 바랍니다.

### 13.7 흔한 실수

- **JSON 출력의 필드 이름을 가볍게 바꾸는 것.** 사람 눈에는 사소해도 사용자의 자동화를 깨뜨립니다.
- **종료 코드의 의미를 문서화하지 않는 것.** 문서화하지 않으면 "우연히 그렇게 동작하던 것"이 사실상의 사양이 됩니다.
- **CHANGELOG를 커밋 목록으로 대신하는 것.** 사용자는 "무엇이 바뀌어서 내가 무엇을 해야 하는가"를 알고 싶어 합니다.
- **릴리스 과정이 특정 개발자의 컴퓨터에 의존하는 것.** 그 사람이 없으면 보안 패치도 배포할 수 없습니다. CI에서 재현 가능해야 합니다.
- **MSRV를 선언만 하고 CI에서 검증하지 않는 것.** 의존성 업데이트 한 번으로 조용히 깨집니다.

---

## 부록 A. 출시 전 점검 목록

- [ ] `main.rs`는 얇고, 핵심 로직은 `lib.rs` 아래에 있습니다.
- [ ] 모든 경로를 `PathBuf`로 다루고, UTF-8이 아닌 입력을 처리합니다.
- [ ] 결과는 표준 출력, 메시지와 로그는 표준 오류로 나갑니다.
- [ ] 출력에 `BufWriter`를 쓰고 명시적으로 `flush()`합니다.
- [ ] 깨진 파이프에서 패닉하지 않습니다.
- [ ] 종료 코드가 문서화되어 있고 통합 테스트로 고정되어 있습니다.
- [ ] 오류 메시지에 대상(경로, URL)과 동작이 포함됩니다.
- [ ] `--color`, `NO_COLOR`, 터미널 여부에 따라 색상이 결정됩니다.
- [ ] 진행 표시는 터미널이 아닐 때 숨겨집니다.
- [ ] 대화형 확인에는 `--yes` 같은 비대화형 경로가 있습니다.
- [ ] 외부 프로세스를 셸 없이 인자 분리로 호출합니다.
- [ ] 자동 업데이트를 제공한다면 내장 공개 키로 서명을 검증하고 다운그레이드를 거부합니다.
- [ ] 비밀 값을 명령줄 인자로 받지 않고 로그에 남기지 않습니다.
- [ ] `Cargo.lock`을 커밋하고 릴리스는 `--locked`로 빌드합니다.
- [ ] `cargo fmt`, `cargo clippy`, `cargo test`, `cargo deny`가 CI에서 실행됩니다.
- [ ] 셸 자동완성과 man 페이지가 배포물에 포함됩니다.

## 부록 B. "확인 필요"로 표시한 항목 모음

이 문서에서 확신할 수 없어 "확인 필요"로 표시한 항목입니다. 실제 적용 전에 공식 문서나 각 크레이트의 변경 이력에서 확인하시기 바랍니다.

- `rust-toolchain.toml`에 고정할 Rust 버전, `Cargo.toml`의 `rust-version` 값, 사용할 에디션
- `toml`, `reqwest`, `indicatif`, `tracing-indicatif` 등 버전 변화가 잦은 크레이트의 현재 버전
- `assert_cmd`에서 바이너리를 찾는 API의 현재 권장 형태
- `std::env::set_var`가 `unsafe`가 된 에디션
- `tracing-subscriber`의 `log` 브리지 기본 활성 여부
- `insta` 필터 설정 방법
- Windows 배치 파일 인자 처리 취약점이 수정된 Rust 버전
- `self_update` 크레이트의 서명 검증 지원 방식
- `cargo-dist`의 현재 명칭과 기능 범위, GitHub Actions 각 액션의 버전
- `cargo-zigbuild`의 glibc 버전 지정 문법
- `cargo-deny` 설정 키 이름
- MSRV 인식 의존성 리졸버의 도입 버전과 활성화 조건
- 할당자 교체, 정규식 캐시 경합, 디버그/릴리스 빌드 속도 차이 등의 구체적 수치
- macOS 바이너리 서명과 공증 요구 사항
