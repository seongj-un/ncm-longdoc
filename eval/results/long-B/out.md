# Rust로 만드는 CLI 도구 개발 실무 핸드북

## Rust로 CLI를 만드는 이유와 프로젝트 시작

Python이나 Node.js로 만든 CLI를 다른 사람에게 건네면 대개 런타임 버전과 의존성 설치 문제가 먼저 생깁니다. Rust로 만든 CLI는 이 문제를 상당 부분 없애 주지만, 그 대가로 개발하는 쪽이 치르는 비용이 있습니다. 이 장에서는 그 득실을 짚은 다음, 핸드북 전체에서 따라갈 예제 도구 `logsift`의 프로젝트 뼈대를 세웁니다.

### Rust를 고르는 이유와 비용

Rust 컴파일러는 실행 파일 하나를 만들어 냅니다. 사용자는 인터프리터나 가상 환경 없이 그 파일만 받아 실행합니다. 런타임을 띄우는 과정이 없어 시작이 빠르고, 이 점은 셸 스크립트 안에서 수백 번 불리는 도구일수록 체감이 큽니다. 소유권 규칙 덕분에 해제된 메모리 접근이나 데이터 경쟁 같은 오류는 컴파일 단계에서 걸러집니다. 인자 파싱의 clap, 직렬화의 serde처럼 CLI에 자주 쓰는 크레이트도 이미 자리를 잡았습니다.

Go도 단일 바이너리와 빠른 시작이라는 장점을 공유합니다. Go와 비교하면 Rust는 가비지 컬렉터가 없고 타입 시스템이 더 엄격하며, 그만큼 배우는 데 시간이 더 듭니다. Python·Node.js와 비교하면 배포는 단순해지지만 "고치고 바로 실행"하는 속도는 느려집니다.

비용도 분명합니다. 의존성이 늘수록 컴파일 시간이 길어지고, 소유권과 트레이트에 익숙해지기까지 컴파일러와 씨름하는 기간이 있습니다. 한 번 쓰고 버릴 스크립트나 팀 혼자 쓰는 짧은 자동화에는 이 비용이 이득보다 큽니다. 반대로 여러 플랫폼의 사용자에게 배포하고, 오래 유지보수하며, 큰 입력을 다루는 도구라면 Rust가 잘 맞습니다.

### logsift와 디렉터리 구조

`logsift`는 로그 파일 또는 표준 입력(stdin)에서 패턴과 레벨로 줄을 걸러 내고 요약 통계를 내는 CLI입니다. 하위 명령으로 `filter`, `stats`, `self-update`를 둡니다. 프로젝트는 `cargo new`로 시작합니다.

```bash
cargo new logsift
cd logsift
```

`cargo new`는 `Cargo.toml`과 `src/main.rs`만 만듭니다. 여기에 파일을 더해 다음 구조로 잡습니다.

```text
logsift/
├── Cargo.toml
├── src/
│   ├── main.rs    # 얇은 진입점
│   ├── lib.rs     # 실제 로직과 run 함수
│   ├── cli.rs     # Cli, Command 정의
│   ├── config.rs  # Config 정의
│   └── error.rs   # SiftError 정의
└── tests/         # 통합 테스트
```

핵심은 `main.rs`를 얇게 두는 것입니다. 로직을 `lib.rs` 쪽 라이브러리 크레이트에 모아 두면 단위 테스트에서 함수를 직접 부를 수 있고, `tests/`의 통합 테스트도 같은 코드를 공유합니다. 오류 처리도 라이브러리와 바이너리의 역할을 나누기 쉬워집니다.

```rust
// src/main.rs: 진입점은 run 호출만 합니다
fn main() -> Result<(), Box<dyn std::error::Error>> {
    logsift::run()
}
```

```rust
// src/lib.rs: 모듈을 선언하고 run을 공개합니다
pub mod cli;
pub mod config;
pub mod error;

pub fn run() -> Result<(), Box<dyn std::error::Error>> {
    // 인자 파싱, 설정 병합, 하위 명령 실행이 여기에 들어갑니다
    Ok(())
}
```

`Box<dyn std::error::Error>`는 임시 반환 타입이며, 3장에서 `SiftError`와 anyhow로 바꿉니다.

### Cargo.toml과 실행

`Cargo.toml`의 `[package]`에는 패키지 이름, 버전, 에디션과 함께 `description`, `license`를 처음부터 적어 둡니다. 배포 채널 대부분이 이 값을 읽기 때문입니다.

```toml
[package]
name = "logsift"
version = "0.1.0"
edition = "2021"  # 에디션 확인 필요
description = "로그를 패턴과 레벨로 걸러 내고 요약하는 CLI"
license = "MIT OR Apache-2.0"

[dependencies]
clap = { version = "4", features = ["derive"] }  # 버전 확인 필요
```

개발 중에는 `cargo run`으로 빌드와 실행을 한 번에 합니다. `--` 앞은 cargo가 받는 인자이고, 뒤는 `logsift`에 넘기는 인자입니다.

```bash
cargo run -- filter --level error app.log
cargo build   # 결과물은 target/debug/logsift
```

디버그 빌드는 최적화를 하지 않으므로 속도를 판단할 때는 `--release`로 빌드한 결과를 씁니다. 릴리스 프로필 설정은 10장에서 다룹니다.

워크스페이스는 코어 라이브러리 하나를 여러 바이너리나 플러그인이 공유할 때처럼 크레이트를 여러 개 함께 관리해야 할 때 씁니다. `logsift` 정도의 도구는 단일 크레이트 안의 모듈 분리로 충분하고, 필요해지면 그때 나눠도 늦지 않습니다.

### 흔한 실수

- 모든 로직을 `main.rs`에 몰아넣습니다. 테스트하려면 바이너리를 매번 실행해야 하고, 나중에 `lib.rs`로 옮기는 작업이 커집니다.
- `cargo run filter --level error`처럼 `--`를 빠뜨립니다. cargo가 `--level`을 자기 옵션으로 해석해 오류를 냅니다.
- 처음부터 워크스페이스로 크레이트를 잘게 쪼갭니다. 경계가 정해지기 전에 나누면 크레이트 사이 공개 API만 늘어납니다.
- 디버그 빌드의 실행 속도로 성능을 판단합니다. 최적화된 릴리스 빌드와 차이가 크므로 측정은 릴리스 빌드로 합니다.

뼈대가 섰으니 다음 장에서는 `src/cli.rs`와 `src/config.rs`를 채웁니다. clap으로 `Cli`와 `Command`를 정의하고, 설정 파일과 환경 변수를 하나의 `Config`로 합치는 방법을 봅니다.

## 인자 파싱(clap)과 설정 파일

앞 장에서 비워 둔 `src/cli.rs`와 `src/config.rs`를 채웁니다. 이 장의 목표는 명령줄 인자, 환경 변수, 설정 파일을 모아 `logsift`가 실행할 값 하나로 합치는 것입니다.

### derive API로 `Cli`와 `Command` 정의하기

clap은 Rust CLI에서 가장 널리 쓰이는 인자 파서입니다. 구조체에 속성을 붙이면 파서가 만들어지는 derive API를 쓰면, Python의 click 데코레이터나 Go cobra의 명령 정의와 비슷한 일을 타입 선언만으로 끝냅니다. 먼저 의존성을 추가합니다.

```toml
[dependencies]
clap = { version = "4", features = ["derive", "env"] }  # 버전 확인 필요
serde = { version = "1", features = ["derive"] }  # 버전 확인 필요
toml = "0"  # 버전 확인 필요
directories = "5"  # 버전 확인 필요
```

```rust
use clap::{ArgAction, Parser, Subcommand, ValueEnum};
use std::path::PathBuf;

#[derive(Parser)]
#[command(name = "logsift", version, about = "로그를 걸러 내고 요약합니다")]
pub struct Cli {
    /// 설정 파일 경로
    #[arg(long, global = true, env = "LOGSIFT_CONFIG")]
    pub config: Option<PathBuf>,
    /// 자세한 출력(-v, -vv)
    #[arg(short, long, global = true, action = ArgAction::Count)]
    pub verbose: u8,
    /// 조용한 출력(-q, -qq)
    #[arg(short, long, global = true, action = ArgAction::Count)]
    pub quiet: u8,
    /// JSON으로 출력
    #[arg(long, global = true)]
    pub json: bool,
    #[command(subcommand)]
    pub command: Command,
}

#[derive(Subcommand)]
pub enum Command {
    /// 패턴과 레벨로 줄을 걸러 냅니다
    Filter {
        /// 찾을 패턴
        pattern: String,
        /// 로그 파일(없으면 표준 입력)
        files: Vec<PathBuf>,
        #[arg(long, value_enum, env = "LOGSIFT_LEVEL")]
        level: Option<Level>,
        // 1 이상만 허용
        #[arg(long, value_parser = clap::value_parser!(u32).range(1..))]
        max: Option<u32>,
    },
    /// 요약 통계를 냅니다
    Stats { files: Vec<PathBuf> },
    /// 새 릴리스로 교체합니다
    SelfUpdate,
}

#[derive(Clone, Copy, Debug, ValueEnum, serde::Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Level { Error, Warn, Info, Debug }
```

`bool` 필드는 값을 받지 않는 플래그(`--json`)가 되고, `Option<T>` 필드는 값을 받는 옵션(`--level warn`)이 됩니다. `#[arg]`가 붙지 않은 `pattern`과 `files`는 위치 인자입니다. 열거형 변형 `SelfUpdate`는 케밥 표기로 바뀌어 `logsift self-update`가 됩니다. `verbose`와 `quiet`는 `ArgAction::Count`로 받는 `u8` 횟수 플래그라서 `-vv`처럼 겹쳐 쓴 횟수가 그대로 값이 됩니다. 이 횟수를 로그 레벨로 바꾸는 방법은 6장에서 다룹니다.

검증은 파싱 단계에서 끝냅니다. `value_enum`은 정해진 값 외에는 거부하고 `--help`에 허용 값을 보여 줍니다. `value_parser`는 범위 검사나 `fn(&str) -> Result<T, String>` 형태의 사용자 정의 파서를 받습니다. 검증이 여기서 끝나면 `lib.rs`의 로직은 이미 올바른 타입의 값만 받습니다. `env = "..."`는 명령줄에 값이 없을 때 환경 변수를 읽으며, `env` 기능 플래그가 있어야 컴파일됩니다. `--help`, `--version`, 사용법 오류 메시지는 clap이 알아서 만들어 줍니다. 속성 대신 코드로 인자를 조립하는 builder API도 있는데, 인자 목록을 실행 중에 정해야 할 때 고려합니다.

### 설정 파일 읽기

설정 파일은 `serde`로 역직렬화합니다. 모든 항목을 생략 가능하게 두고, 오타 난 키를 조용히 넘기지 않도록 `deny_unknown_fields`를 붙입니다.

```rust
use directories::ProjectDirs;
use serde::Deserialize;
use std::{io::ErrorKind, path::{Path, PathBuf}};

#[derive(Debug, Default, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Config {
    pub level: Option<Level>,
    pub max: Option<u32>,
}

// --config가 없으면 플랫폼별 기본 위치
pub fn config_path(explicit: Option<PathBuf>) -> Option<PathBuf> {
    explicit.or_else(|| {
        ProjectDirs::from("", "", "logsift")
            .map(|d| d.config_dir().join("config.toml"))
    })
}

pub fn load(path: &Path) -> Result<Config, SiftError> {
    match std::fs::read_to_string(path) {
        Ok(text) => Ok(toml::from_str(&text)?),
        // 파일이 없으면 오류가 아니라 기본값
        Err(e) if e.kind() == ErrorKind::NotFound => Ok(Config::default()),
        Err(e) => Err(e.into()),
    }
}
```

`ProjectDirs`는 리눅스, macOS, Windows에서 각 플랫폼 관례에 맞는 설정 디렉터리를 돌려줍니다. 플랫폼별 정확한 경로는 크레이트 문서에서 확인이 필요합니다. 더 가벼운 `dirs` 크레이트로 `config_dir()`만 써도 됩니다. 사용자가 `--config`로 경로를 직접 지정할 수 있게 두는 것이 관례입니다. `load`가 돌려주는 `SiftError`의 설계는 3장에서 다룹니다.

### 우선순위 병합

우선순위는 명령줄 > 환경 변수 > 설정 파일 > 기본값입니다. clap의 `env`가 앞의 두 단계를 이미 처리하므로, 코드에서는 `Option`을 차례로 겹치기만 하면 됩니다.

```rust
let level = cli_level.or(config.level).unwrap_or(Level::Info);
let max = cli_max.or(config.max).unwrap_or(1000);
```

핵심은 clap 쪽 옵션을 `Option<T>`로 두고 `default_value`를 붙이지 않는 것입니다. clap이 기본값을 채워 버리면 사용자가 값을 줬는지 구분할 수 없어 설정 파일 값이 늘 가려집니다. 기본값은 병합 마지막 단계 한 곳에만 둡니다.

### 흔한 실수

- 옵션에 `default_value`를 붙여 설정 파일 값이 무시됩니다. 기본값은 병합 단계로 옮깁니다.
- `#[arg(env = ...)]`를 쓰면서 Cargo.toml에 `env` 기능을 빠뜨려 컴파일 오류를 만납니다.
- 설정 파일이 없을 때 오류로 끝냅니다. 처음 설치한 사용자는 설정 파일이 없는 것이 정상입니다.
- 설정 경로를 `~/.config`로 하드코딩해 Windows에서 깨집니다. `directories`나 `dirs`로 찾습니다.
- 값 검증을 파싱 뒤 로직 곳곳에 흩어 둡니다. `value_enum`과 `value_parser`로 파싱 단계에 모읍니다.

셸 자동 완성과 man 페이지 생성은 10장에서, 설정 격리 테스트는 7장에서 다룹니다. 3장에서는 `load`가 돌려준 오류를 사용자에게 어떻게 보여 주고 어떤 종료 코드로 끝낼지 정합니다.

## 오류 처리(thiserror, anyhow)와 종료 코드

clap이 사용법 오류를 처리하고 나면 나머지 실패는 모두 `logsift`가 직접 다뤄야 합니다. 파일이 없거나 패턴이 잘못되었거나 설정이 깨진 경우입니다. Rust CLI에서 흔히 쓰는 방식은 역할을 둘로 나누는 것입니다. 호출자가 오류 종류를 보고 분기해야 하는 `lib.rs`는 thiserror로 구체적인 오류 타입을 정의합니다. 사용자에게 메시지를 보여 주기만 하면 되는 `main.rs`는 anyhow로 맥락을 덧붙입니다.

### 라이브러리 쪽: thiserror로 `SiftError` 정의

```rust
// src/error.rs
use std::path::PathBuf;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum SiftError {
    #[error("입력 파일을 열 수 없습니다: {}", .path.display())]
    OpenInput {
        path: PathBuf,
        #[source] // 원인 사슬에 I/O 오류를 연결
        source: std::io::Error,
    },
    #[error("잘못된 패턴입니다")]
    InvalidPattern(#[from] regex::Error), // `?`로 자동 변환
    #[error("설정 오류: {0}")]
    Config(String),
}
```

`#[from]`을 붙이면 `regex::Error`가 `?`에서 `SiftError`로 바뀌고, 그 원인이 `source()`로 이어집니다. `InvalidPattern`의 메시지에 원인을 다시 넣지 않은 이유는 아래에서 원인 사슬을 따로 출력하기 때문입니다. 넣으면 같은 문장이 두 번 나옵니다.

라이브러리의 공개 함수가 `anyhow::Result`를 돌려주면 호출자는 "파일이 없어서"인지 "패턴이 틀려서"인지를 타입으로 구분할 수 없습니다. 그래서 anyhow는 바이너리 쪽에만 둡니다.

```toml
[dependencies]
thiserror = "2"  # 버전 확인 필요
anyhow = "1"     # 버전 확인 필요
```

### 바이너리 쪽: anyhow로 맥락 붙이기

`?`만 이어 붙이면 사용자는 "No such file or directory" 한 줄만 보고 어떤 파일인지 알 수 없습니다. `context`와 `with_context`는 "무엇을 하다가 실패했는지"를 한 겹씩 쌓습니다. 문자열을 만드는 비용이 있으면 클로저를 받는 `with_context`를 씁니다.

```rust
// src/main.rs
use std::process::ExitCode;
use anyhow::Context;
use clap::Parser;
use logsift::{cli::Cli, config, SiftError};

fn run() -> anyhow::Result<()> {
    let cli = Cli::parse();
    // 2장의 config_path로 경로를 정하고, 없으면 기본값
    let config = match config::config_path(cli.config.clone()) {
        Some(path) => config::load(&path)
            .with_context(|| format!("설정을 불러오지 못했습니다: {}", path.display()))?,
        None => config::Config::default(),
    };
    logsift::run(&cli, &config).context("로그를 처리하지 못했습니다")?;
    Ok(())
}

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            eprintln!("error: {err}");
            for cause in err.chain().skip(1) {
                eprintln!("  caused by: {cause}");
            }
            exit_code_for(&err)
        }
    }
}

fn exit_code_for(err: &anyhow::Error) -> ExitCode {
    // 맥락을 덧붙인 뒤에도 원래 타입으로 꺼낼 수 있음
    match err.downcast_ref::<SiftError>() {
        Some(SiftError::OpenInput { .. }) => ExitCode::from(3),
        Some(SiftError::InvalidPattern(_)) => ExitCode::from(2),
        _ => ExitCode::FAILURE,
    }
}
```

### `main`이 `Result`를 돌려줄 때와 `ExitCode`를 돌려줄 때

`fn main() -> anyhow::Result<()>`라고만 써도 동작합니다. 오류가 나면 표준 라이브러리가 오류를 `Debug` 형식으로 표준 오류(stderr)에 출력하고 종료 코드 1로 끝냅니다. 빠르게 시작하기에는 충분하지만 두 가지가 아쉽습니다. 메시지 형식을 고를 수 없고, 모든 실패가 종료 코드 1로 뭉쳐집니다. 위 예처럼 로직을 `run()`으로 빼고 `main`은 `ExitCode`를 돌려주면 출력 형식과 종료 코드를 모두 직접 정할 수 있습니다. Go에서 `main` 끝에 `os.Exit(code)`를 부르던 자리를 Rust에서는 `ExitCode` 반환이 맡는다고 보면 됩니다.

### 종료 코드 대응표

`logsift`는 다음처럼 정합니다.

| 종료 코드 | 의미 | 예 |
| --- | --- | --- |
| 0 | 성공 | 필터링 완료 |
| 1 | 일반 오류, 내부 오류 | 예상하지 못한 I/O 실패 |
| 2 | 사용법 오류 | 잘못된 플래그(clap 관례), 잘못된 패턴 |
| 3 | 입력 없음 | 입력 파일을 열 수 없음 |
| 130 | 사용자 중단 | Ctrl-C로 중단된 경우(셸 관례 128 + 시그널 번호, 확인 필요) |

BSD 계열의 sysexits 관례(`EX_USAGE`, `EX_NOINPUT` 등, 구체 번호는 확인 필요)를 참고할 수는 있지만 따르는 도구는 많지 않습니다. grep처럼 "일치하는 줄 없음"을 별도 코드로 둘지도 설계 선택입니다. 셸 스크립트가 `logsift filter`의 결과로 분기한다면 유용합니다. Ctrl-C 신호를 받아 정리한 뒤 이 코드로 끝내는 방법은 5장에서 다룹니다. 어떤 표를 고르든 종료 코드는 스크립트가 의존하는 계약입니다. 한번 공개하면 함부로 바꾸지 않습니다. 버전 관리에서 이를 어떻게 다루는지는 13장에서 설명합니다.

### 사용자에게 보여 줄 오류 메시지

오류는 표준 출력(stdout)이 아니라 표준 오류로 보냅니다. 그래야 `logsift filter ... > out.log`처럼 결과를 파일로 돌려도 오류 메시지가 결과에 섞이지 않습니다. 위 코드는 다음처럼 출력합니다.

```bash
$ logsift filter ERROR missing.log
error: 로그를 처리하지 못했습니다
  caused by: 입력 파일을 열 수 없습니다: missing.log
  caused by: No such file or directory (os error 2)
```

한 줄로 줄이고 싶다면 `eprintln!("error: {err:#}")`처럼 대체 형식 `{:#}`를 씁니다. anyhow는 이 형식에서 원인 사슬을 `: `로 이어 붙입니다.

### 패닉과 오류의 구분

패닉은 버그를, 오류는 예상 가능한 실패를 뜻합니다. 사용자 입력, 파일, 네트워크처럼 바깥에서 오는 실패는 모두 `Result`로 돌려줍니다. `unwrap`과 `expect`는 "여기서 `None`이 나오면 코드가 틀린 것"이라는 불변식에만 씁니다. Python에서는 예외 하나로 두 경우를 함께 다루지만, Rust는 Go의 `error` 반환과 `panic`처럼 둘을 나눕니다.

`std::process::exit`은 그 자리에서 프로세스를 끝내므로 스택에 남은 값의 소멸자(`Drop`)를 실행하지 않습니다. `BufWriter`에 남은 출력이 플러시되지 않고, `tempfile`이 만든 임시 파일도 지워지지 않습니다. 함수 깊은 곳에서 `exit`을 부르지 말고 오류를 `main`까지 올려 `ExitCode`로 돌려주는 편이 안전합니다.

### 흔한 실수

- 라이브러리 공개 함수에서 `anyhow::Result`를 돌려줍니다. 호출자가 오류 종류별로 매칭할 수 없습니다.
- 맥락 없이 `?`만 이어 붙입니다. 사용자는 어떤 파일이 문제인지 모른 채 "No such file or directory"만 봅니다.
- `#[error]` 메시지에 원인을 넣고 원인 사슬도 출력해 같은 문장이 두 번 나옵니다.
- 모든 실패를 종료 코드 1로 뭉뚱그리거나, 오류 메시지를 `println!`으로 표준 출력에 씁니다.
- 깊은 함수에서 `std::process::exit`을 불러 버퍼 플러시와 정리를 건너뜁니다.

오류가 생겼을 때의 처리를 정했으니, 다음 장에서는 `logsift`가 실제로 데이터를 읽고 쓰는 파일과 표준 입출력을 다룹니다. 파이프가 닫혔을 때 나는 `BrokenPipe`를 오류로 보고하지 않고 조용히 끝내는 방법도 그 장에서 설명합니다.

## 파일과 표준 입출력 다루기

`logsift`는 `logsift filter app.log`처럼 파일 경로를 받기도 하고, `cat app.log | logsift filter -`처럼 표준 입력(stdin)을 받기도 합니다. 이 장은 입력과 출력을 다루는 코드를 정리합니다. I/O 오류는 앞 장에서 정한 대로 `SiftError`와 anyhow 맥락으로 넘긴다고 가정합니다.

입력 쪽에서는 두 경우를 `Box<dyn BufRead>` 하나로 통일하면, `filter`와 `stats`의 처리 로직이 입력이 어디서 왔는지 몰라도 됩니다. 경로 인자는 clap에서 `PathBuf`로 받습니다.

```rust
use std::fs::File;
use std::io::{self, BufRead, BufReader};
use std::path::Path;

// "-"이면 표준 입력, 아니면 파일을 연다
pub fn open_input(path: &Path) -> io::Result<Box<dyn BufRead>> {
    if path == Path::new("-") {
        Ok(Box::new(io::stdin().lock()))
    } else {
        Ok(Box::new(BufReader::new(File::open(path)?)))
    }
}
```

경로는 `String`이 아니라 `Path`/`PathBuf`로 다룹니다. 운영체제의 경로는 UTF-8이라는 보장이 없고, 파일 이름 조각은 `OsStr`/`OsString`으로 표현합니다. 사용자에게 보여 줄 때는 `path.display()`를 쓰고, `to_str().unwrap()`으로 억지로 문자열을 만들지 않습니다.

### 읽기와 쓰기를 빠르게

`println!`은 호출할 때마다 표준 출력(stdout)을 잠급니다. Rust의 표준 출력은 터미널이 아닐 때도 줄 단위로 버퍼링하므로, 줄을 많이 쓰면 줄마다 시스템 호출이 일어납니다. 잠금을 한 번 잡고 `BufWriter`로 감싸면 둘 다 피합니다.

읽기에서는 `BufRead::lines()`가 걸림돌입니다. 로그에 UTF-8이 아닌 바이트가 한 줄이라도 섞이면 `lines()`는 오류를 내고 멈춥니다. `read_until(b'\n', &mut buf)`로 바이트 버퍼를 재사용하며 읽고, 바이트 문자열 검색은 `bstr` 크레이트에 맡기면 줄마다 `String`을 할당하지도 않습니다. 사람에게 보여 줄 부분만 `String::from_utf8_lossy`로 손실 변환하는 방법도 있습니다.

```rust
use bstr::ByteSlice;
use std::io::{self, BufRead, BufWriter, Write};

pub fn filter_lines(input: &mut dyn BufRead, pattern: &[u8]) -> io::Result<()> {
    let mut out = BufWriter::new(io::stdout().lock());
    let mut buf = Vec::new();
    loop {
        buf.clear();
        if input.read_until(b'\n', &mut buf)? == 0 {
            break; // 입력 끝
        }
        if buf.contains_str(pattern) {
            out.write_all(&buf)?;
        }
    }
    out.flush() // 드롭에 맡기면 flush 오류가 무시된다
}
```

마지막 `flush`는 빠뜨리면 안 됩니다. `BufWriter`는 드롭될 때도 남은 내용을 쓰지만, 그때 생긴 오류는 조용히 버립니다.

### 파이프가 닫혔을 때

`logsift filter app.log | head`에서 `head`가 열 줄을 읽고 끝나면, `logsift`의 다음 쓰기는 `ErrorKind::BrokenPipe`로 실패합니다. Rust 프로그램은 SIGPIPE를 기본으로 무시하므로 시그널로 죽지 않고 쓰기 오류로 돌아옵니다(플랫폼별 세부 동작은 확인 필요). 이건 사용자가 의도한 상황이니 오류 메시지 없이 성공으로 끝냅니다.

```rust
fn is_broken_pipe(err: &anyhow::Error) -> bool {
    err.chain().any(|c| {
        c.downcast_ref::<std::io::Error>()
            .is_some_and(|e| e.kind() == std::io::ErrorKind::BrokenPipe)
    })
}
// main에서: Err(e) if is_broken_pipe(&e) => ExitCode::SUCCESS
```

### 출력 파일을 원자적으로 바꾸기

`--output` 파일에 바로 덮어쓰다가 중간에 끊기면 반쯤 쓴 파일이 남습니다. 같은 디렉터리에 임시 파일을 만들어 다 쓴 뒤 이름을 바꾸면, 대상 파일은 옛 내용이나 새 내용 중 하나만 갖습니다. 이름 바꾸기는 같은 파일 시스템 안에서만 원자적이므로 임시 파일을 `/tmp`가 아니라 대상 디렉터리에 만듭니다.

```rust
use std::io::{self, Write};
use std::path::Path;
use tempfile::NamedTempFile;

pub fn write_atomic(target: &Path, body: &[u8]) -> io::Result<()> {
    let dir = target.parent()
        .filter(|p| !p.as_os_str().is_empty())
        .unwrap_or(Path::new("."));
    let mut tmp = NamedTempFile::new_in(dir)?;
    tmp.write_all(body)?;
    tmp.as_file().sync_all()?; // 디스크에 내린 뒤 교체
    tmp.persist(target)?;      // 이름 바꾸기로 교체
    Ok(())
}
```

### 사람용 출력과 기계용 출력

표준 라이브러리의 `std::io::IsTerminal` 트레이트로 `io::stdout().is_terminal()`을 확인하면 출력이 터미널로 가는지 알 수 있습니다. 터미널이면 사람이 읽기 좋은 요약을, 파이프나 파일이면 줄마다 한 결과씩 쓰는 단순한 형식을 고릅니다.

자동 판단에만 기대지 않도록 `--json` 플래그를 두어 기계용 형식을 명시적으로 고르게 합니다. `serde_json::to_writer`로 결과마다 JSON 객체 하나를 쓰고 줄바꿈을 붙이는 JSON Lines 방식은 스트리밍과 `jq` 처리에 맞고, 전체를 배열 하나로 쓰는 방식은 `stats`처럼 결과가 하나인 명령에 맞습니다. 어느 쪽이든 결과는 표준 출력에만 쓰고, 진단 메시지는 표준 오류(stderr)로 보냅니다.

### 흔한 실수

- 루프 안에서 `println!`을 남발해 줄마다 잠금과 시스템 호출을 반복합니다.
- `lines()`로 읽다가 UTF-8이 아닌 한 줄 때문에 처리 전체가 멈춥니다.
- `BrokenPipe`를 일반 오류처럼 보고해 `| head` 뒤에 오류 메시지가 찍힙니다.
- 출력 파일에 직접 덮어써서 중단되면 깨진 파일이 남습니다.
- `BufWriter`의 `flush`를 빼먹어 쓰기 오류를 놓칩니다.

여러 로그 파일을 병렬로 읽고 결과 순서를 맞추는 방법은 다음 장에서 다룹니다.

## 비동기와 병렬 처리(tokio, rayon)

입력 하나를 빠르게 읽는 구조가 갖춰졌으면, 이제 로그 파일 수십 개나 원격 엔드포인트 여러 곳을 한 번에 다룰 차례입니다. 도구를 고르기 전에 작업이 CPU 바운드인지 I/O 바운드인지부터 가립니다. 로컬 파일을 파싱하고 집계하는 일은 CPU를 쓰는 시간이 길어서 스레드를 여러 개 돌리는 rayon이 맞습니다. 네트워크 응답을 기다리는 일은 대부분 대기 시간이므로, 스레드 몇 개로 많은 작업을 번갈아 처리하는 tokio 런타임이 맞습니다. Go라면 둘 다 고루틴으로 처리하고 Node.js라면 이벤트 루프 하나로 처리하지만, Rust는 두 경우에 쓰는 도구가 다릅니다.

### CLI에 꼭 비동기가 필요한가

파일 몇 개를 차례로 읽는 도구라면 동기 코드로 충분합니다. 병렬화가 필요해도 rayon은 기존 반복자 코드의 `iter()`를 `par_iter()`로 바꾸는 정도로 붙습니다. tokio를 넣으면 의존성과 컴파일 시간이 늘고, `async`가 호출 사슬을 따라 위로 번집니다. 원격 호출이 도구의 핵심 기능일 때만 비동기를 고릅니다.

```toml
[dependencies]
rayon = "1"  # 버전 확인 필요
tokio = { version = "1", features = ["rt-multi-thread", "macros", "sync", "signal"] }  # 버전 확인 필요
```

tokio는 필요한 기능만 켭니다. `reqwest`도 함께 추가하되 버전은 직접 확인합니다.

### rayon으로 여러 파일 집계하기

`logsift stats`가 파일마다 따로 통계를 내고 마지막에 합치는 예입니다. 공유 `Mutex<Stats>`에 모든 스레드가 쓰게 하면 잠금 경쟁이 생기므로, 각자 집계한 뒤 합치는 편이 낫습니다.

```rust
use rayon::prelude::*;
use std::path::PathBuf;

#[derive(Default)]
pub struct Stats { pub lines: u64, pub errors: u64 }

impl Stats {
    fn merge(mut self, other: Stats) -> Stats {
        self.lines += other.lines;
        self.errors += other.errors;
        self
    }
}

pub fn stats_parallel(paths: &[PathBuf]) -> Result<Stats, SiftError> {
    paths
        .par_iter()
        .map(|p| stats_for_file(p)) // 파일마다 독립 집계
        .try_reduce(Stats::default, |a, b| Ok(a.merge(b)))
}
```

스레드 수는 기본으로 CPU 코어 수를 따릅니다. 사용자가 `--jobs` 옵션으로 정하게 하려면 `rayon::ThreadPoolBuilder::new().num_threads(n).build_global()`을 시작 시 한 번 호출합니다. 환경 변수 `RAYON_NUM_THREADS`도 같은 역할을 합니다.

### tokio로 여러 엔드포인트 동시에 조회하기

`JoinSet`에 작업을 넣고 끝나는 대로 거둡니다. `Semaphore`는 동시에 나가는 요청 수를 `--jobs` 값으로 묶습니다.

```rust
use std::sync::Arc;
use tokio::{sync::Semaphore, task::JoinSet};

async fn fetch_one(client: &reqwest::Client, url: &str) -> Result<String, reqwest::Error> {
    client.get(url).send().await?.error_for_status()?.text().await
}

pub async fn fetch_all(urls: Vec<String>, jobs: usize) -> Vec<(usize, Result<String, reqwest::Error>)> {
    let client = reqwest::Client::new();
    let sem = Arc::new(Semaphore::new(jobs));
    let mut set = JoinSet::new();
    for (i, url) in urls.into_iter().enumerate() {
        let (client, sem) = (client.clone(), sem.clone());
        set.spawn(async move {
            let _permit = sem.acquire_owned().await.expect("세마포어가 닫힘");
            (i, fetch_one(&client, &url).await)
        });
    }
    let mut out = Vec::new();
    while let Some(joined) = set.join_next().await {
        out.push(joined.expect("작업이 패닉함"));
    }
    out.sort_by_key(|(i, _)| *i); // 입력 순서로 되돌림
    out
}
```

작업별 오류는 바로 중단하지 않고 결과와 함께 모읍니다. `main`에서는 실패한 항목을 `SiftError`로 바꾸거나 anyhow로 맥락을 붙여 보고합니다.

비동기 함수 안에서 큰 파일을 `std::fs`로 읽거나 무거운 파싱을 돌리면 런타임 워커 스레드가 막혀 다른 작업이 멈춥니다. 이런 일은 `tokio::task::spawn_blocking`으로 블로킹 전용 스레드에 넘기고 그 결과를 `.await`합니다.

### Ctrl-C 처리

중단 신호를 받아도 임시 파일 정리와 버퍼 비우기 같은 정상 종료 경로는 지켜야 합니다. 이때 종료 코드는 셸 관례에 따라 128에 SIGINT 번호 2를 더한 130으로 둡니다(확인 필요). 3장의 대응표에도 같은 값을 둡니다. tokio 환경에서는 `tokio::select!`로 본 작업과 `tokio::signal::ctrl_c()`를 경쟁시킵니다.

```rust
tokio::select! {
    results = fetch_all(urls, cli.jobs) => print_results(results)?,
    _ = tokio::signal::ctrl_c() => {
        eprintln!("중단되었습니다");
        std::process::exit(130); // 확인 필요: 정리 작업을 마친 뒤 호출
    }
}
```

동기 코드나 rayon 환경에서는 `ctrlc` 크레이트로 핸들러를 등록해 `Arc<AtomicBool>` 플래그를 세우고, 각 파일 처리 앞에서 플래그를 확인해 일찍 빠져나옵니다.

### 출력 순서

병렬 작업은 끝나는 순서가 입력 순서와 다릅니다. rayon의 `collect`는 입력 순서를 보존하므로 결과를 모은 뒤 한 번에 출력하면 됩니다. tokio에서는 위 예처럼 인덱스를 붙여 모은 뒤 정렬합니다. 여러 스레드가 표준 출력에 직접 쓰면 줄이 섞이므로, 출력은 한 곳에서 `stdout().lock()`을 잡고 처리합니다.

### 흔한 실수

- 비동기 함수 안에서 `std::fs`나 무거운 연산을 그대로 돌려 런타임을 막습니다.
- 동시성 제한 없이 수백 개 요청을 한꺼번에 보내 상대 서버나 파일 디스크립터 한도에 걸립니다.
- 이미 tokio 런타임 안에서 또 런타임을 만들어 `block_on`을 중첩 호출하면 패닉이 납니다.
- 완료 순서가 입력 순서와 같다고 가정하고 출력합니다.
- 몇 줄짜리 작은 작업에 `par_iter`를 붙여 스레드 조율 비용 때문에 오히려 느려집니다. 효과는 측정으로 확인합니다(11장).

병렬 작업이 길어지면 사용자에게 진행 상황을 보여 줘야 하고, 동시에 도는 작업을 로그로 추적할 방법도 필요합니다. 다음 장에서는 표준 오류로 진단을 남기는 로깅을 다룹니다.

## 로깅과 진단

`logsift`가 여러 파일을 나눠 처리하기 시작하면 지금 어느 파일을 읽는지, 왜 이 줄이 걸러졌는지를 볼 방법이 필요합니다. 이 장은 결과물을 더럽히지 않고 진단 정보를 남기는 방법을 다룹니다.

먼저 원칙 하나를 정합니다. 결과물은 표준 출력으로, 로그와 진단은 표준 오류로 보냅니다. `logsift filter --level error app.log | wc -l`처럼 파이프로 이어 쓸 때 로그가 표준 출력에 섞이면 줄 수가 틀어지고, `--json` 출력은 파싱이 깨집니다. Python의 `logging`이 기본으로 표준 오류에 쓰는 것과 같은 관례입니다.

### tracing으로 로그 설정하기

`tracing`과 `tracing-subscriber`를 씁니다. `EnvFilter`를 쓰려면 `tracing-subscriber`의 `env-filter` 기능을 켜야 합니다. `Cli`에는 `-v`/`-q`를 횟수 플래그로 둡니다.

```rust
// cli.rs: Cli 구조체 안
#[arg(short, long, action = clap::ArgAction::Count, global = true)]
pub verbose: u8,
#[arg(short, long, action = clap::ArgAction::Count, global = true)]
pub quiet: u8,

// main.rs
use tracing_subscriber::{fmt, EnvFilter};

fn init_logging(verbose: u8, quiet: u8) {
    let level = match (quiet, verbose) {
        (q, _) if q > 0 => "error",
        (_, 0) => "warn",
        (_, 1) => "info",
        (_, 2) => "debug",
        _ => "trace",
    };
    // RUST_LOG가 있으면 플래그보다 우선
    let filter = EnvFilter::try_from_default_env()
        .unwrap_or_else(|_| EnvFilter::new(format!("logsift={level}")));
    fmt().with_env_filter(filter).with_writer(std::io::stderr).init();
}
```

레벨 매핑은 관례일 뿐이고 도구마다 정합니다. 중요한 것은 `RUST_LOG`와 플래그 중 무엇이 이기는지를 하나로 정해 도움말에 적는 일입니다. 기본 필터를 `logsift=...`로 좁히면 `reqwest` 같은 의존성의 로그 소음이 빠집니다. 의존성 로그가 필요할 때는 `RUST_LOG=logsift=debug,reqwest=info`처럼 크레이트별로 지정합니다.

`log`와 `env_logger` 조합도 단순한 도구에는 충분합니다. `tracing`을 고르는 이유는 스팬과 구조화된 필드입니다. `tracing-log` 호환 계층이 `log` 레코드를 받아 주므로 `log`를 쓰는 의존성과도 함께 씁니다.

### 스팬으로 작업 단위 추적하기

스팬은 "파일 하나 처리"나 "하위 명령 하나 실행" 같은 작업 범위를 표시합니다. 스팬 안에서 남긴 로그에는 스팬의 필드가 함께 찍힙니다.

```rust
for path in &paths {
    let span = tracing::info_span!("file", path = %path.display());
    let _enter = span.enter();
    let lines = sift_file(path)?;
    tracing::debug!(lines, "파일 처리 완료");
}
```

함수 전체를 스팬으로 감쌀 때는 `#[tracing::instrument]`를 붙입니다. 비동기 작업에서는 `enter()` 가드를 `.await` 너머로 들고 가지 말고 `#[instrument]`나 `Instrument::instrument`로 퓨처에 스팬을 붙입니다.

### 오류 진단 정보와 로그 파일

오류 메시지는 3장에서 정한 형식을 그대로 씁니다. `error: ...` 한 줄 뒤에 `caused by:` 줄로 원인 사슬을 이어 표준 오류에 출력합니다. 이 장에서 더하는 것은 `--debug`를 켰을 때의 차이 하나입니다. `--debug`일 때는 같은 오류를 `{:?}`로 찍습니다. anyhow의 `Debug` 형식은 원인 사슬을 보여 준 뒤 캡처된 백트레이스를 덧붙이므로, 기본 출력과 달라지는 점은 백트레이스가 붙는다는 것입니다.

```rust
if let Err(err) = logsift::run(&cli) {
    if cli.debug {
        eprintln!("error: {err:?}"); // 원인 사슬 + 백트레이스
    } else {
        eprintln!("error: {err}");
        for cause in err.chain().skip(1) {
            eprintln!("caused by: {cause}"); // 3장의 기본 형식
        }
    }
    // 종료 코드는 3장의 대응표를 따름
}
```

백트레이스는 `RUST_BACKTRACE=1`(요약)이나 `RUST_BACKTRACE=full`(전체)을 설정해야 캡처됩니다. 버그 보고를 부탁할 때 `RUST_BACKTRACE=1 logsift --debug ...`로 다시 실행해 달라고 안내하면 됩니다. 릴리스 빌드에서 백트레이스에 함수 이름과 줄 번호가 나오려면 디버그 정보가 남아 있어야 하며, 이 설정은 빌드 장에서 다룹니다.

로그를 파일로 남기려면 `tracing-appender`를 씁니다. `tracing_appender::non_blocking`이 돌려주는 guard를 `main` 끝까지 살려 두어야 버퍼에 남은 로그가 기록됩니다. 오래 도는 도구가 아니라면 "표준 오류를 파일로 리디렉션하라"고 안내하는 단순한 방식도 충분합니다.

### 패닉 훅

패닉은 버그이며, 오류와의 구분은 오류 처리 장에서 정한 대로입니다. 그래도 사용자가 패닉을 만났을 때 낯선 스택 정보 대신 보고 방법을 보여 주면 좋습니다. `main` 첫 줄에 `human_panic::setup_panic!();`을 넣으면 보고서 파일 경로와 버그 보고 안내를 출력합니다. 직접 만들려면 `std::panic::set_hook`으로 메시지를 바꿉니다. `human-panic`이 어떤 빌드에서 동작하는지는 크레이트 문서로 확인이 필요합니다.

### 흔한 실수

- 디버그용 `println!`이 남아 로그가 표준 출력에 섞입니다. 진단은 `tracing` 매크로나 `eprintln!`으로 씁니다.
- 구독자를 두 번 초기화해 `init()`이 패닉합니다. 테스트나 라이브러리 코드에서는 `try_init()`을 씁니다.
- `tracing-appender`의 guard를 `let _ = ...`로 받아 바로 버려 로그가 유실됩니다. `let _guard`처럼 이름을 붙여 살려 둡니다.
- 진행 표시줄과 로그가 같은 표준 오류에 그려져 화면이 깨집니다. 해결은 터미널 UI 장에서 다룹니다.
- 토큰이나 비밀번호를 로그 필드에 그대로 기록합니다. 비밀값 다루기는 보안 장에서 다룹니다.

로그와 오류 출력이 표준 오류로 모였으니, 다음 장에서는 표준 출력과 표준 오류, 종료 코드를 테스트로 고정합니다.

## 테스트(단위, 통합, 스냅샷)

`logsift`의 로직을 처음부터 `lib.rs`에 두었기 때문에 테스트는 세 층으로 나눠 쓸 수 있습니다. 함수 단위로 검사하는 단위 테스트, 바이너리를 실제로 실행하는 통합 테스트, 긴 출력을 통째로 고정하는 스냅샷 테스트입니다. 먼저 테스트 전용 의존성을 `[dev-dependencies]`에 넣습니다.

```toml
[dev-dependencies]
assert_cmd = "2"   # 버전 확인 필요
predicates = "3"   # 버전 확인 필요
assert_fs = "1"    # 버전 확인 필요
insta = { version = "1", features = ["json", "filters"] }  # 버전 확인 필요
```

### 단위 테스트

4장의 `filter_lines(&mut dyn BufRead, &[u8]) -> io::Result<()>`는 걸러 낸 줄을 표준 출력에 바로 씁니다. 이대로는 테스트에서 결과를 붙잡기 어려우므로, 여기서는 출력 대상을 `&mut dyn Write`로 받는 세 번째 인자를 더해 시그니처를 조금 바꿨습니다. `main`에서는 잠근 표준 출력을 넘기고, 테스트에서는 `Vec<u8>`을 넘겨 쓰인 바이트를 검사합니다. `&[u8]`이 `BufRead`를 구현하므로 입력도 파일 없이 바이트 문자열로 줍니다.

```rust
// src/lib.rs
// 4장 시그니처에서 출력 대상만 인자로 뺐습니다
pub fn filter_lines(
    input: &mut dyn BufRead,
    pattern: &[u8],
    out: &mut dyn Write,
) -> io::Result<()> {
    // 본문은 4장과 같고, 표준 출력 대신 out에 씁니다
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn 패턴이_든_줄만_남긴다() {
        let mut input: &[u8] = b"INFO start\nERROR disk full\nINFO done\n";
        let mut out = Vec::new();
        filter_lines(&mut input, b"ERROR", &mut out).unwrap();
        assert_eq!(out, b"ERROR disk full\n");
    }
}
```

Go의 `testing`이 같은 패키지 안에 테스트를 두듯, Rust도 `#[cfg(test)]` 모듈을 같은 파일에 두고 비공개 함수까지 검사합니다.

### 통합 테스트

`tests/cli.rs`는 별도 크레이트로 컴파일되어 `logsift` 바이너리를 외부에서 실행합니다. `assert_cmd`가 실행과 검사를, `predicates`가 조건 표현을 맡습니다.

```rust
// tests/cli.rs
use assert_cmd::Command;
use assert_fs::prelude::*;
use predicates::prelude::*;

fn logsift(dir: &assert_fs::TempDir) -> Command {
    let mut cmd = Command::cargo_bin("logsift").unwrap();
    // 사용자 환경과 실제 설정 파일을 차단
    cmd.env_clear()
        .env("NO_COLOR", "1")
        .arg("--config")
        .arg(dir.child("config.toml").path());
    cmd
}

#[test]
fn 파일에서_오류_줄을_거른다() {
    let dir = assert_fs::TempDir::new().unwrap();
    let log = dir.child("app.log");
    log.write_str("INFO a\nERROR b\n").unwrap();

    logsift(&dir)
        .args(["filter", "--level", "error"])
        .arg(log.path())
        .assert()
        .success()
        .stdout(predicate::str::contains("ERROR b"))
        .stderr(predicate::str::is_empty());
}

#[test]
fn 알_수_없는_옵션은_사용법_오류() {
    let dir = assert_fs::TempDir::new().unwrap();
    logsift(&dir).arg("--nope").assert().code(2);
}
```

표준 입력은 `.arg("-").write_stdin("ERROR x\n")`으로 주입합니다. 3장에서 정한 종료 코드 대응표가 실제로 지켜지는지도 이렇게 `.code(n)`으로 확인합니다. 입력 파일이 없을 때, 패턴이 잘못됐을 때 같은 경우마다 테스트를 하나씩 두면 종료 코드라는 계약이 몰래 바뀌는 일을 막습니다. `TempDir`은 드롭될 때 디렉터리를 지우므로 테스트끼리 파일을 공유하지 않습니다. `tempfile` 크레이트를 직접 써도 됩니다.

환경 격리가 중요한 이유는 `cargo test`가 테스트를 여러 스레드에서 동시에 돌리기 때문입니다. 테스트 안에서 `std::env::set_var`로 프로세스 전역 환경 변수를 바꾸면 다른 테스트가 그 값을 읽습니다. 자식 프로세스에만 적용되는 `env()`, `env_remove()`, `env_clear()`를 쓰고, 설정 파일 경로는 2장의 `--config` 옵션으로 임시 디렉터리를 가리키게 합니다. `env_clear()`가 너무 많이 지운다면(예: Windows에서 필요한 변수) `RUST_LOG`나 `NO_COLOR`처럼 출력에 영향을 주는 변수만 골라 정리합니다.

### 스냅샷 테스트

`logsift stats`의 요약처럼 여러 줄짜리 출력은 기대값을 코드에 적기 번거롭습니다. insta는 첫 실행 결과를 `snapshots/` 아래 파일로 저장하고 이후 실행과 비교합니다.

```rust
#[test]
fn stats_출력_형식() {
    let dir = assert_fs::TempDir::new().unwrap();
    let out = logsift(&dir)
        .args(["stats", "tests/fixtures/sample.log"])
        .output()
        .unwrap();
    let text = String::from_utf8(out.stdout).unwrap();
    insta::with_settings!({filters => vec![
        (r"\d{4}-\d{2}-\d{2}T[\d:.]+Z?", "[TIME]"), // 시각 치환
    ]}, {
        insta::assert_snapshot!(text);
    });
}
```

결과가 달라지면 테스트가 실패하고 `.snap.new` 파일이 생깁니다. `cargo insta review`로 차이를 하나씩 보고 승인하거나 거절합니다. 승인한 스냅샷 파일은 저장소에 커밋해야 다른 환경에서도 같은 기준으로 비교합니다. `--json` 출력은 `assert_json_snapshot!`으로 구조를 비교하고, 특정 필드는 redaction으로 가립니다.

시각, 임시 디렉터리 경로, 소요 시간처럼 실행마다 바뀌는 값이 스냅샷에 들어가면 테스트는 내 컴퓨터에서만 통과합니다. 위처럼 필터로 치환하거나, 처음부터 고정된 시각이 찍힌 픽스처 로그를 입력으로 써서 변하는 값이 출력에 나오지 않게 합니다.

### 그 밖의 도구

`trycmd`는 `.toml`이나 `.md` 파일에 명령과 기대 출력을 적어 두고 명령 단위로 한꺼번에 검사합니다. 문서의 사용 예가 실제 동작과 어긋나지 않는지 확인하는 데 잘 맞습니다. `proptest`는 임의 입력을 만들어 성질을 검사합니다. 아래 예도 단위 테스트와 같은 시그니처로 `Vec<u8>`에 쓴 뒤 줄 수를 셉니다.

```rust
proptest::proptest! {
    #[test]
    fn 결과_줄_수는_입력_이하(lines in proptest::collection::vec("[A-Z a-z]{0,20}", 0..50)) {
        let joined = lines.join("\n");
        let mut input = joined.as_bytes();
        let mut out = Vec::new();
        filter_lines(&mut input, b"ERROR", &mut out).unwrap();
        // 출력도 BufRead로 읽어 줄 수를 셉니다
        let out_lines = out.as_slice().lines().count();
        proptest::prop_assert!(out_lines <= lines.len());
    }
}
```

### 흔한 실수

- 통합 테스트가 개발자 홈의 실제 설정 파일을 읽어, 내 컴퓨터에서는 통과하고 다른 환경에서는 실패합니다. 설정 경로를 항상 명시합니다.
- 스냅샷에 절대 경로나 실행 시각이 그대로 남습니다. 필터나 고정 픽스처로 걸러 냅니다.
- `cargo insta accept`로 바뀐 스냅샷을 검토 없이 모두 승인해 회귀를 기준으로 굳혀 버립니다.
- 색상 코드가 출력에 섞여 문자열 비교가 실패합니다. 테스트에서는 `NO_COLOR`나 색상 플래그로 색을 명시적으로 끕니다(색상 규칙은 8장).
- 테스트 코드에서 `std::env::set_var`로 전역 환경 변수를 바꿔 병렬 테스트끼리 간섭합니다.

테스트가 출력의 모양을 고정했으니, 다음 장에서는 그 출력을 사람이 읽기 좋게 색상과 진행 표시, 표로 꾸미는 방법을 다룹니다.

## 터미널 UI와 색상, 진행 표시

`logsift`의 결과가 정확해도 사람이 읽기 어렵거나, 반대로 꾸밈 때문에 파이프 뒤의 `grep`이 깨진다면 실무에서 쓰기 어렵습니다. 이 장은 색상, 진행 표시, 표, 대화형 입력을 다루되, 모든 꾸밈은 "출력 대상이 사람일 때만 켠다"는 한 가지 원칙을 따릅니다.

### 색상 출력과 `--color` 관례

색상 크레이트는 성격이 조금씩 다릅니다. `anstyle`은 스타일 값만 정의하고, `anstream`은 출력하는 순간 대상 스트림을 보고 이스케이프 코드를 지우거나 Windows 콘솔용으로 바꿉니다. clap도 이 계열을 쓰므로 함께 쓰기 편합니다. `owo-colors`는 할당 없이 문자열에 색을 입히는 가벼운 크레이트이고, `colored`는 API가 단순해 처음 쓰기 쉽습니다. Python의 `rich`처럼 모든 것을 한 크레이트가 맡지는 않으므로 역할별로 고릅니다.

```toml
[dependencies]
anstream = "0"  # 버전 확인 필요
anstyle = "1"  # 버전 확인 필요
indicatif = "0"  # 버전 확인 필요
comfy-table = "7"  # 버전 확인 필요
```

색을 켤지는 하나의 함수로 판단합니다. 우선순위는 명시한 `--color` 옵션, 비어 있지 않은 `NO_COLOR` 환경 변수, 터미널 여부 순입니다. `--color`는 s02에서 본 `value_enum`으로 받고, 터미널 판단은 s04의 `IsTerminal`을 그대로 씁니다.

```rust
use clap::ValueEnum;
use std::io::IsTerminal;

#[derive(Clone, Copy, Debug, ValueEnum)]
pub enum ColorMode { Auto, Always, Never }

pub fn use_color(mode: ColorMode) -> bool {
    match mode {
        ColorMode::Always => true,
        ColorMode::Never => false,
        ColorMode::Auto => {
            // NO_COLOR는 값이 비어 있지 않을 때만 색을 끈다
            let no_color = std::env::var_os("NO_COLOR")
                .is_some_and(|v| !v.is_empty());
            !no_color && std::io::stdout().is_terminal()
        }
    }
}
```

`anstream`을 쓴다면 결과에 따라 `anstream::ColorChoice::Never.write_global()`처럼 전역 설정만 바꾸고, 출력은 `anstream::println!`으로 합니다. `CLICOLOR_FORCE` 같은 관련 변수를 따를지는 크레이트마다 다르므로 문서를 확인합니다(확인 필요).

### 진행 표시줄과 스피너

`logsift stats`가 큰 파일 여러 개를 집계할 때는 `indicatif`로 진행 상황을 보여 줍니다. 진행 표시는 반드시 표준 오류에 그려야 표준 출력의 결과가 오염되지 않습니다. s05의 병렬 집계 구조는 그대로 두고, 작업이 끝날 때마다 `inc(1)`만 부릅니다.

```rust
use indicatif::{ProgressBar, ProgressStyle};
use std::io::IsTerminal;

pub fn make_bar(total: u64, quiet: bool) -> ProgressBar {
    // -q이거나 표준 오류가 터미널이 아니면 그리지 않는다
    if quiet || !std::io::stderr().is_terminal() {
        return ProgressBar::hidden();
    }
    let bar = ProgressBar::new(total); // 기본 출력 대상은 표준 오류
    let style = ProgressStyle::with_template("{spinner} [{bar:30}] {pos}/{len} {wide_msg}")
        .expect("템플릿 문법 오류");
    bar.set_style(style.progress_chars("=> "));
    bar
}
```

전체 양을 모르면 `ProgressBar::new_spinner()`로 스피너를 씁니다. 진행 표시가 그려지는 동안 일반 `println!`이나 `tracing` 로그를 내보내면 줄이 겹쳐 화면이 깨집니다. 짧은 메시지는 `bar.println(...)`으로, 로그 출력처럼 다른 코드가 쓰는 경우는 `bar.suspend(|| ...)`로 감싸 잠시 지웠다가 다시 그립니다. 여러 줄을 동시에 보여 줄 때는 `MultiProgress`가 있습니다. 끝나면 `finish_and_clear()`로 흔적을 지웁니다.

### 표 출력과 터미널 너비

요약 통계는 `comfy-table`(또는 `tabled`)로 표를 만들면 읽기 좋습니다. `ContentArrangement::Dynamic`을 지정하면 터미널 너비에 맞춰 칸 안에서 줄을 바꿉니다. 직접 너비를 알아야 하면 `terminal_size` 같은 크레이트를 쓰고(확인 필요), 너비를 얻지 못하면 80열 같은 고정값으로 물러섭니다. `--json`을 받았을 때는 표를 만들지 않고 s04의 기계용 출력만 냅니다.

### 대화형 입력

로그 파일을 지우거나 덮어쓰기 전에 확인을 받는다면 `dialoguer`의 `Confirm`이나 `Select`를 씁니다. 표준 입력이 터미널이 아니거나 CI 환경이면 프롬프트를 띄우지 않습니다. 안전한 기본값을 쓰거나, 위험한 작업이면 `--yes` 플래그 없이는 오류로 끝냅니다. 그렇지 않으면 아무도 답하지 않는 프롬프트에서 프로세스가 무한정 기다립니다.

### 전체 화면 TUI와 Windows

`ratatui` 같은 전체 화면 TUI는 실시간으로 갱신되는 화면을 키보드로 조작하는 것이 도구의 본질일 때만 고릅니다. `logsift`처럼 입력을 받아 결과를 내고 끝나는 도구에는 과하고, 파이프와 함께 쓰기도 어렵습니다.

Windows에서는 오래된 콘솔이 ANSI 이스케이프 코드를 해석하지 못할 수 있습니다. `anstream`은 이런 환경에서 코드를 지우거나 콘솔 API로 바꿔 처리합니다(세부 동작 확인 필요). 유니코드 스피너 문자가 일부 글꼴에서 깨질 수 있으므로 ASCII 문자로 된 대체 스타일을 준비해 둡니다.

### 흔한 실수

- 진행 표시를 표준 출력에 그려 `logsift stats > out.txt` 결과 파일에 제어 문자가 섞입니다.
- 파이프로 보낼 때도 색을 켜 두어 다음 명령의 패턴 일치가 실패합니다.
- `NO_COLOR`를 무시하거나, 값이 빈 문자열일 때도 색을 끕니다.
- CI에서 확인 프롬프트가 떠 작업이 멈춘 채 시간 제한까지 기다립니다.
- 진행 표시 중에 `println!`을 그대로 불러 화면이 깨집니다.

다음 장에서는 `logsift`가 외부 명령을 안전하게 실행하는 법과, 여기서 만든 진행 표시를 다운로드에 쓰는 `logsift self-update`의 흐름을 다룹니다.

## 외부 프로세스 호출과 서명된 업데이트

`logsift`가 압축된 로그를 풀거나 `git`으로 저장소 정보를 읽으려면 외부 명령을 불러야 합니다. 이 장의 앞부분은 `std::process::Command`를 안전하게 쓰는 법을, 뒷부분은 `logsift self-update`가 새 바이너리를 내려받아 검증하고 교체하는 흐름을 다룹니다.

### 셸을 거치지 않고 인자 배열로 넘기기

첫 원칙은 셸 문자열을 조립하지 않는 것입니다. `sh -c "zcat {path} | grep {pattern}"`처럼 사용자 입력을 문자열에 끼워 넣으면, 패턴에 `; rm -rf ~` 같은 값이 들어왔을 때 셸이 그대로 실행합니다. 이것이 명령 주입입니다. `Command::new(prog).arg(..).args(..)`는 셸 없이 운영체제에 프로그램과 인자 배열을 직접 넘기므로 인자 안의 특수 문자가 해석되지 않습니다. Python `subprocess.run`에서 `shell=False`로 리스트를 넘기는 방식, Go `exec.Command`와 같은 모델입니다.

셸이 없어도 남는 위험이 하나 있습니다. 파일 이름이 `-`로 시작하면 받는 프로그램이 옵션으로 해석합니다. 대부분의 도구가 지원하는 `--` 구분자를 위치 인자 앞에 넣어 막습니다.

```rust
use std::process::{Command, Stdio};
use std::io::{BufRead, BufReader};

// 압축 로그를 zcat으로 풀어 줄 단위로 읽음
pub fn read_gz(path: &std::path::Path) -> Result<Vec<String>, SiftError> {
    let mut child = Command::new("zcat")
        .arg("--")          // 이후 인자는 옵션으로 해석하지 않음
        .arg(path)
        .stdout(Stdio::piped())
        .stderr(Stdio::inherit())
        .spawn()
        .map_err(|e| match e.kind() {
            std::io::ErrorKind::NotFound => SiftError::ToolMissing("zcat".into()),
            _ => SiftError::Io(e),
        })?;
    let out = child.stdout.take().expect("piped로 설정함");
    let lines = BufReader::new(out).lines()
        .collect::<Result<_, _>>()
        .map_err(SiftError::Io)?;
    let status = child.wait().map_err(SiftError::Io)?; // 좀비 프로세스를 남기지 않도록 반드시 기다림
    if !status.success() {
        return Err(SiftError::ToolFailed { tool: "zcat".into(), code: status.code() });
    }
    Ok(lines)
}
```

실행 파일이 아예 없는 경우(`io::ErrorKind::NotFound`)와 실행은 됐지만 실패한 경우는 서로 다른 `SiftError` 변형으로 나눕니다. 이 장에서 쓰는 변형은 3장의 정의에 없으므로 여기서 `SiftError`에 추가합니다.

```rust
// src/error.rs의 SiftError에 이 장에서 추가하는 변형
#[error("{0}을(를) PATH에서 찾지 못했습니다")]
ToolMissing(String),
#[error("외부 명령을 실행하는 중 입출력 오류가 났습니다")]
Io(#[source] std::io::Error),
#[error("{tool}이(가) 실패했습니다 (종료 코드: {code:?})")]
ToolFailed { tool: String, code: Option<i32> },
#[error("업데이트 파일의 서명이 올바르지 않습니다")]
BadSignature,
```

새 종료 코드는 만들지 않고 3장 표의 범주를 재사용합니다. `ToolMissing`은 동작에 필요한 것이 없다는 뜻이므로 "입력 없음"에, `Io`, `ToolFailed`, `BadSignature`는 "일반/내부 오류"(1)에 대응시킵니다. 미리 확인하고 싶으면 `which` 크레이트로 실행 파일 위치를 찾아 "zcat을 PATH에서 찾지 못했습니다" 같은 오류 메시지를 만듭니다. `which`는 Windows의 `.exe` 확장자 차이도 처리합니다.

### output, status, spawn 고르기

| 메서드 | 입출력 | 용도 |
| --- | --- | --- |
| `output()` | 표준 출력·표준 오류를 모두 메모리에 모은 뒤 반환 | 출력이 작은 명령(버전 조회 등) |
| `status()` | 부모의 입출력을 상속, 상태만 반환 | 사용자 화면에 그대로 보여 줄 명령 |
| `spawn()` | `Child`를 받아 파이프로 스트리밍 | 출력이 크거나 줄 단위로 처리할 때 |

입출력 연결은 `Stdio::piped()`, `Stdio::inherit()`, `Stdio::null()`로 정합니다. 자식의 표준 입력에 데이터를 쓸 때는 다 쓴 뒤 `child.stdin`을 drop해야 자식이 입력 끝을 알고 종료합니다. 표준 출력과 표준 오류를 둘 다 `piped()`로 받으면서 한쪽만 읽으면, 다른 쪽 파이프 버퍼가 차서 자식이 멈추고 부모도 기다리기만 하는 교착이 생깁니다. 둘 다 필요하면 `output()`을 쓰거나 한쪽을 별도 스레드에서 읽습니다.

`ExitStatus`는 `success()`로 성공 여부를, `code()`로 종료 코드를 줍니다. 유닉스에서 시그널로 죽은 프로세스는 `code()`가 `None`이며, `std::os::unix::process::ExitStatusExt`의 `signal()`로 시그널 번호를 얻습니다.

### 시간 제한

표준 라이브러리의 `Child`에는 타임아웃 인자가 없습니다. `try_wait`로 주기적으로 확인하다가 기한을 넘기면 `kill()` 후 `wait()`까지 호출합니다. `wait-timeout` 같은 크레이트가 이 패턴을 감싸 줍니다(크레이트 이름과 API 확인 필요).

```rust
use std::time::{Duration, Instant};

fn wait_with_timeout(child: &mut std::process::Child, limit: Duration)
    -> std::io::Result<Option<std::process::ExitStatus>> {
    let start = Instant::now();
    loop {
        if let Some(status) = child.try_wait()? {
            return Ok(Some(status));
        }
        if start.elapsed() >= limit {
            child.kill()?;
            child.wait()?; // 종료된 자식을 회수
            return Ok(None);
        }
        std::thread::sleep(Duration::from_millis(50));
    }
}
```

tokio 런타임 안에서는 `tokio::process::Command`를 씁니다. API는 표준 `Command`와 거의 같고, `tokio::time::timeout`으로 `wait()`를 감싸면 시간 제한이 됩니다. `kill_on_drop(true)`를 켜 두면 타임아웃으로 핸들을 버릴 때 자식도 함께 정리됩니다. async 함수 안에서 표준 `Command`의 `output()`을 그대로 부르면 작업 스레드를 막으므로 피합니다.

### logsift self-update의 흐름

자가 업데이트는 다음 순서를 거칩니다.

1. 릴리스 API에서 최신 버전을 조회하고, 현재 버전보다 낮으면 거부합니다(다운그레이드 방지).
2. 현재 플랫폼의 타깃 트리플에 맞는 아티팩트를 고릅니다. 아티팩트 이름 규칙은 10장에서 정합니다.
3. HTTPS로 아티팩트, 체크섬 파일, 서명 파일을 내려받습니다. 진행 표시는 8장의 `indicatif`를 그대로 씁니다.
4. SHA-256 체크섬을 확인합니다.
5. 바이너리에 내장한 공개키로 서명을 검증합니다.
6. 실행 파일을 원자적으로 교체하고 새 버전을 안내합니다.

체크섬만으로는 출처를 보장하지 못합니다. 체크섬 파일과 아티팩트가 같은 서버에서 오면 공격자가 둘을 함께 바꿔치기할 수 있습니다. 서명 검증에 쓰는 공개키를 빌드 시점에 바이너리 안에 넣어 두면, 다운로드 경로가 오염되어도 비밀키 없이는 통과하는 서명을 만들 수 없습니다. minisign 형식은 `minisign-verify` 크레이트로, 원시 Ed25519 서명은 `ed25519-dalek`으로 검증합니다. Sigstore(cosign)도 대안입니다.

```rust
use minisign_verify::{PublicKey, Signature};

// 빌드 시 내장한 공개키 (값은 예시)
const PUBKEY: &str = "RWQ...공개키...";

fn verify(artifact: &[u8], sig_text: &str) -> Result<(), SiftError> {
    // 아래 API 세부는 확인 필요
    let pk = PublicKey::from_base64(PUBKEY).map_err(|_| SiftError::BadSignature)?;
    let sig = Signature::decode(sig_text).map_err(|_| SiftError::BadSignature)?;
    pk.verify(artifact, &sig, false).map_err(|_| SiftError::BadSignature)
}
```

검증을 통과하면 교체합니다. 4장에서 본 것처럼 같은 디렉터리의 임시 파일에 쓰고 실행 권한을 준 뒤 이름을 바꾸면 중간에 실패해도 원래 바이너리가 남습니다. Windows는 실행 중인 바이너리를 바로 덮어쓰지 못하는데, `self-replace` 크레이트가 이 차이를 감춰 줍니다(동작 세부는 확인 필요). 다운로드부터 교체까지 묶은 `self_update` 같은 통합 크레이트도 있습니다. 설치 위치에 쓰기 권한이 없으면 교체를 시도하지 말고, 권한 문제임을 밝히는 오류로 끝냅니다.

### 패키지 관리자로 설치했을 때

Homebrew, Scoop, `cargo install`, 리눅스 패키지로 설치한 바이너리를 스스로 바꾸면 패키지 관리자의 파일 목록과 버전 기록이 실제 파일과 어긋납니다. 시스템 경로라면 권한 문제도 생깁니다. 그래서 패키지용 빌드에서는 자가 업데이트를 끕니다. Cargo 기능 플래그로 `Command::SelfUpdate` 변형 자체를 빼거나, 빌드 시 설정으로 하위 명령이 "brew upgrade logsift로 업데이트하십시오"처럼 해당 패키지 관리자 명령을 안내하게 합니다.

```toml
[features]
default = ["self-update"]
self-update = ["dep:minisign-verify", "dep:self-replace"]
```

### 흔한 실수

- 사용자 입력을 `sh -c` 문자열에 끼워 넣어 명령 주입을 허용합니다.
- 출력이 큰 명령에 `output()`을 써서 메모리를 낭비하거나, 두 파이프 중 하나만 읽어 교착에 빠집니다.
- `spawn()` 뒤 종료 상태를 확인하지 않아 실패를 성공으로 처리하고, `wait()`를 빠뜨려 좀비 프로세스를 남깁니다.
- 체크섬만 확인하고 서명 검증을 생략합니다.
- 실행 중인 파일을 직접 덮어써 Windows에서 실패하거나, 중간 실패로 바이너리가 깨집니다.

업데이트가 내려받는 아티팩트와 체크섬, 서명 파일을 어떻게 빌드해 올리는지는 다음 장의 빌드와 배포에서 다루고, 서명 키를 어떻게 만들고 보관하는지는 12장에서 이어집니다.

## 빌드와 크로스 컴파일과 배포

`logsift`를 내 컴퓨터 밖으로 내보내려면 바이너리를 어떻게 빌드할지, 어느 플랫폼용으로 만들지, 사용자가 어떤 경로로 받게 할지를 정해야 합니다. Go처럼 환경 변수 하나로 크로스 컴파일이 끝나지는 않지만, 몇 가지 도구를 알면 같은 결과를 얻습니다.

### 릴리스 프로필

`cargo build --release`가 쓰는 설정은 `Cargo.toml`의 `[profile.release]`에서 바꿉니다.

```toml
[profile.release]
opt-level = 3        # 속도 우선. 크기 우선이면 "s" 또는 "z"
lto = "thin"         # 크레이트 경계를 넘는 최적화. "fat"은 더 느리게 빌드됨
codegen-units = 1    # 최적화 여지는 늘고 병렬 빌드는 줄어듦
strip = true         # 심볼 제거로 크기 축소. 백트레이스 함수 이름이 사라짐
panic = "abort"      # 언와인딩 코드 제거
```

모든 항목은 빌드 시간, 바이너리 크기, 디버깅 편의 사이의 맞바꿈입니다. 효과의 크기는 프로젝트마다 다르므로 수치는 직접 재 봐야 합니다(확인 필요). `panic = "abort"`는 따로 따져야 합니다. 패닉이 나면 언와인딩 없이 프로세스가 끝나므로 소멸자가 돌지 않고, `catch_unwind`도 쓸모가 없어집니다. 임시 파일 정리나 `BufWriter` 플러시를 소멸자에 맡겼다면 패닉 시 그 작업이 일어나지 않습니다. 패닉 훅은 abort 전에 호출되지만, `human-panic` 같은 훅을 붙였다면 실제로 메시지가 나오는지 확인합니다.

### 타깃 트리플과 크로스 컴파일

Rust는 빌드 대상을 `아키텍처-벤더-OS-환경` 형식의 타깃 트리플로 부릅니다. `x86_64-unknown-linux-gnu`는 glibc를 쓰는 64비트 리눅스, `x86_64-unknown-linux-musl`은 musl을 쓰는 리눅스, `aarch64-apple-darwin`은 Apple Silicon macOS, `x86_64-pc-windows-msvc`는 MSVC 툴체인을 쓰는 Windows입니다.

```bash
rustup target add x86_64-unknown-linux-musl
cargo build --release --target x86_64-unknown-linux-musl
```

표준 라이브러리는 `rustup target add`로 받지만, 막히는 곳은 대개 링커와 C 라이브러리입니다. 대상 플랫폼용 링커가 없거나 `openssl-sys`처럼 C 코드를 빌드하는 의존성이 있으면 실패합니다. `cross`는 대상별 툴체인을 담은 컨테이너 안에서 빌드해 이 문제를 피하고, `cargo-zigbuild`는 zig를 링커로 써서 컨테이너 없이 여러 타깃과 glibc 버전을 맞춥니다. C 의존성을 아예 없애는 것도 방법입니다. `reqwest`라면 기본 TLS 대신 `rustls` 기능 플래그를 고르면 OpenSSL이 빠집니다.

musl 타깃으로 정적 링크하면 배포판의 glibc 버전과 무관하게 도는 리눅스 바이너리를 얻습니다. 다만 musl 기본 할당자는 할당이 많은 작업에서 느릴 수 있어 측정이 필요하며, 이 부분은 다음 장에서 다룹니다. macOS 유니버설 바이너리는 `x86_64-apple-darwin`과 `aarch64-apple-darwin`을 따로 빌드한 뒤 `lipo -create`로 합칩니다. 배포 전 공증(notarization)이 필요한지는 배포 방식에 따라 다르니 확인이 필요합니다. Windows에서는 MSVC와 GNU 툴체인 중 하나를 고르고(대개 MSVC), 실행 파일 이름의 `.exe`, 경로 구분자와 줄바꿈 차이를 염두에 둡니다. MSVC 런타임을 정적으로 링크하는 `crt-static` 설정도 선택지입니다(확인 필요).

### `build.rs`로 자동 완성과 man 페이지 만들기

clap으로 정의한 `Cli`가 있으면 셸 자동 완성과 man 페이지를 따로 쓰지 않아도 됩니다. `build.rs`는 `logsift` 크레이트 안의 코드를 바로 쓸 수 없으므로 `src/cli.rs`를 `include!`로 끌어옵니다. 이렇게 하려면 `cli.rs`가 다른 모듈을 참조하지 않아야 합니다.

```rust
// build.rs
use clap::CommandFactory;
use clap_complete::{generate_to, Shell};
use std::{env, fs, path::PathBuf};

include!("src/cli.rs");

fn main() -> std::io::Result<()> {
    let out = PathBuf::from(env::var_os("OUT_DIR").unwrap());
    let mut cmd = Cli::command();
    // bash, zsh, fish, PowerShell 자동 완성
    for shell in [Shell::Bash, Shell::Zsh, Shell::Fish, Shell::PowerShell] {
        generate_to(shell, &mut cmd, "logsift", &out)?;
    }
    // man 페이지
    let mut buf = Vec::new();
    clap_mangen::Man::new(cmd).render(&mut buf)?;
    fs::write(out.join("logsift.1"), buf)?;
    println!("cargo:rerun-if-changed=src/cli.rs");
    Ok(())
}
```

```toml
[build-dependencies]
clap = { version = "4", features = ["derive"] }  # 버전 확인 필요
clap_complete = "4"  # 버전 확인 필요
clap_mangen = "0"    # 버전 확인 필요
```

`OUT_DIR`은 찾기 번거로운 경로이므로, 숨김 하위 명령 `logsift completions <SHELL>`을 두고 런타임에 표준 출력으로 내보내는 방식도 많이 씁니다. 패키지 관리자 스크립트가 이 명령을 불러 파일을 만들면 됩니다.

### 배포 채널

| 채널 | 사용자 조건 | 유지 부담 |
|---|---|---|
| GitHub Releases 아티팩트 | 없음(직접 내려받음) | 낮음, 다른 채널의 원본 |
| `cargo install logsift` | Rust 툴체인 필요, 소스에서 빌드 | 낮음 |
| `cargo binstall` | `cargo-binstall` 설치 | 낮음, Releases 아티팩트를 재사용 |
| Homebrew 탭 | macOS/리눅스 Homebrew 사용자 | 포뮬러 갱신 필요 |
| Scoop/winget | Windows 사용자 | 매니페스트 갱신 필요 |
| `cargo-deb`로 만든 `.deb` | Debian 계열 | 패키지 메타데이터 관리 |

아카이브 이름에는 `logsift-<버전>-<타깃 트리플>.tar.gz`처럼 버전과 타깃 트리플을 넣습니다. s09의 `logsift self-update`도 이 규칙에 기대어 자기 플랫폼의 아티팩트를 찾습니다. `cargo-dist`는 빌드, 아카이브, 설치 스크립트 생성, 릴리스 업로드를 한 번에 설정해 주므로 채널이 늘어날수록 손이 덜 갑니다.

### CI 매트릭스 빌드

직접 구성한다면 GitHub Actions 매트릭스로 운영체제와 타깃을 조합합니다.

```yaml
# 액션 버전은 확인 필요
on:
  push:
    tags: ["v*"]
jobs:
  build:
    strategy:
      matrix:
        include:
          - { os: ubuntu-latest,  target: x86_64-unknown-linux-musl }
          - { os: macos-latest,   target: aarch64-apple-darwin }
          - { os: windows-latest, target: x86_64-pc-windows-msvc }
    runs-on: ${{ matrix.os }}
    steps:
      - uses: actions/checkout@v4
      - run: rustup target add ${{ matrix.target }}
      - run: cargo build --release --locked --target ${{ matrix.target }}
      # 아카이브를 만든 뒤 릴리스 아티팩트로 업로드
```

서명과 SBOM은 s12에서, 태그를 붙이고 변경 기록을 쓰는 절차는 s13에서 다룹니다.

### 흔한 실수

- `panic = "abort"`를 켜 놓고 임시 파일 정리나 출력 플러시를 소멸자에 맡겨, 패닉 시 그 작업이 사라집니다.
- `rustup target add`만 하고 크로스 컴파일을 시도해 링커나 `openssl-sys` 빌드에서 막힙니다. `cross`, `cargo-zigbuild`, `rustls` 중 하나로 풉니다.
- glibc 타깃을 최신 배포판에서 빌드해 오래된 배포판에서 실행되지 않습니다. musl을 쓰거나 glibc 버전을 맞춥니다.
- 아카이브 이름에 타깃 트리플을 빠뜨려 `cargo binstall`과 자가 업데이트가 맞는 파일을 고르지 못합니다.
- 자동 완성 파일을 손으로 써서 하위 명령을 추가할 때마다 실제 인자와 어긋납니다.

릴리스 프로필은 크기와 속도의 출발점일 뿐입니다. 다음 장에서는 `logsift`가 실제로 어디서 시간을 쓰는지 측정하고 고치는 방법을 다룹니다.

## 성능 측정과 최적화

`logsift`를 릴리스 빌드로 배포할 수 있게 되었어도 큰 로그 앞에서 느리다는 보고는 들어옵니다. 이때 짐작으로 코드를 고치면 병목이 아닌 곳에 시간을 쓰기 쉽습니다. 이 장의 원칙은 하나입니다. 바꾸기 전에 기준선을 재고, 바꾼 뒤 같은 조건에서 다시 재서 비교합니다. 측정은 항상 `--release` 빌드로 합니다.

### 측정 도구 세 단계

명령 전체의 실행 시간은 `hyperfine`으로 잽니다. 워밍업 실행 뒤 여러 번 돌려 평균과 편차를 보여 주고, 두 명령을 나란히 비교합니다.

```bash
# 이전 버전과 새 버전 비교. 출력은 /dev/null로 보내 터미널 렌더링 시간을 뺌
hyperfine --warmup 3 \
  'logsift-old filter --level error big.log > /dev/null' \
  'target/release/logsift filter --level error big.log > /dev/null'
```

워밍업은 파일 캐시를 채우는 역할도 합니다. 캐시가 찬 상태와 빈 상태는 결과가 크게 다르므로 비교하는 두 명령의 조건을 맞춥니다.

함수 하나의 속도는 `criterion`(또는 `divan`)으로 잽니다. 벤치마크는 `benches/`에 두고 크레이트를 외부에서 가져다 쓰므로, 대상 로직이 `lib.rs` 쪽에 있어야 합니다.

```toml
[dev-dependencies]
criterion = "0"  # 버전 확인 필요

[[bench]]
name = "filter"
harness = false  # criterion이 main을 직접 제공
```

```rust
use criterion::{criterion_group, criterion_main, Criterion};
use std::hint::black_box;

fn bench_match(c: &mut Criterion) {
    let line = "2026-01-01 ERROR db timeout";
    c.bench_function("matches_level", |b| {
        // black_box로 감싸 컴파일러가 계산을 없애지 못하게 함
        b.iter(|| logsift::matches_level(black_box(line)))
    });
}
criterion_group!(benches, bench_match);
criterion_main!(benches);
```

어디서 시간을 쓰는지는 프로파일러로 봅니다. 리눅스에서는 `perf` 기반의 `cargo flamegraph`, 플랫폼을 가리지 않는 쪽으로는 `samply`를 씁니다. 릴리스 빌드에는 기본적으로 디버그 정보가 없어 함수 이름이 보이지 않으므로 프로파일링용 프로필을 따로 둡니다.

```toml
[profile.profiling]
inherits = "release"
debug = true  # 함수 이름과 줄 정보 포함
```

`cargo build --profile profiling`으로 빌드한 뒤 `samply record target/profiling/logsift filter big.log`처럼 실행합니다. 플레임그래프에서 가로 폭은 그 함수가 차지한 시간의 비율이고, 세로는 호출 깊이입니다. 위쪽에서 넓게 퍼진 막대가 먼저 볼 후보입니다.

### 측정에서 자주 드러나는 병목

`logsift filter` 같은 줄 처리 루프에서는 같은 문제가 반복해서 나옵니다. 버퍼링의 기본 개념은 4장에서 다뤘고, 여기서는 프로파일에 어떻게 드러나는지와 고친 모습만 봅니다.

1. 버퍼 없는 출력: 줄마다 시스템 호출이 일어나 `write` 계열 함수가 프로파일을 차지합니다.
2. 줄마다 새 `String` 할당: `lines()`는 줄마다 문자열을 새로 만듭니다. 할당 함수가 넓게 보이면 의심합니다.
3. 정규식 반복 컴파일: 루프 안의 `Regex::new`는 매번 패턴을 컴파일합니다.
4. 불필요한 `clone`: 빌림으로 충분한 곳에서 복사합니다.
5. 표준 출력 잠금 반복: `println!`은 호출마다 잠금을 잡고 풉니다.

다섯 가지를 모두 고친 루프는 다음과 같습니다. 4장에서처럼 줄을 `String`이 아닌 바이트 버퍼로 읽어, UTF-8이 아닌 줄이 섞여도 멈추지 않게 합니다.

```rust
use regex::bytes::Regex; // 바이트 슬라이스에 바로 매칭
use std::io::{BufRead, BufWriter, Write};

pub fn filter(mut input: impl BufRead, re: &Regex) -> Result<(), SiftError> {
    // 정규식은 호출하는 쪽에서 한 번만 만들어 넘김
    let mut out = BufWriter::new(std::io::stdout().lock()); // 잠금 한 번, 버퍼링
    let mut line = Vec::new(); // 바이트 버퍼 하나를 재사용
    while input.read_until(b'\n', &mut line)? != 0 {
        if re.is_match(&line) {
            out.write_all(&line)?; // clone 없이 빌려 씀
        }
        line.clear();
    }
    out.flush()?;
    Ok(())
}
```

정규식을 함수 안에 둬야 한다면 `std::sync::LazyLock`이나 `once_cell`로 처음 한 번만 컴파일합니다. 여러 파일을 나눠 처리하는 병렬화(5장)는 이런 단일 스레드 병목을 걷어 낸 뒤에 검토해야 효과를 제대로 잴 수 있습니다.

### 시작 시간과 바이너리 크기

셸 스크립트 안에서 짧게 여러 번 불리는 CLI는 처리량보다 시작 시간이 중요합니다. `hyperfine 'logsift --help'`처럼 가벼운 명령을 재면 초기화 비용이 드러납니다. 설정 파일 파싱이나 무거운 전역 초기화를 실제로 필요한 하위 명령 안으로 미루는 것이 흔한 처방입니다.

바이너리 크기는 `cargo bloat --release --crates`로 크레이트별 비중을, `-n`으로 큰 함수를 확인합니다. 크기를 차지하는 크레이트가 보이면 기능 플래그를 끄거나 의존성을 바꿉니다. 릴리스 프로필의 `opt-level`, `lto`, `strip` 설정은 10장에서 다뤘고, 크기와 속도는 서로 맞바꾸는 관계라 두 지표를 함께 재야 합니다.

### 할당자 교체와 PGO

할당이 많은 작업이라면 전역 할당자를 `mimalloc`으로 바꾸는 선택지가 있습니다. musl 정적 링크 빌드에서 기본 할당자가 느리다는 지적이 있어 이 선택지가 자주 거론됩니다(확인 필요).

```rust
use mimalloc::MiMalloc;

#[global_allocator]
static GLOBAL: MiMalloc = MiMalloc; // 프로그램 전체의 할당자를 교체
```

효과는 작업 성격에 따라 달라서 없을 때도 있으므로 `hyperfine`으로 전후를 비교한 뒤에만 남깁니다. 실제 실행 기록으로 컴파일러 최적화를 이끄는 PGO(profile-guided optimization)도 있으며, `cargo-pgo` 같은 도구가 과정을 돕습니다(확인 필요).

### 흔한 실수

- 디버그 빌드로 측정합니다. 디버그 빌드의 병목은 릴리스 빌드와 다를 때가 많습니다.
- 측정 없이 최적화합니다. 고친 뒤 빨라졌는지 확인할 기준선이 없습니다.
- `black_box` 없이 마이크로벤치마크를 씁니다. 컴파일러가 결과를 쓰지 않는 계산을 지워 버려 비정상적으로 빠른 결과가 나옵니다.
- 디스크 캐시 상태나 터미널 렌더링 시간을 섞어 잽니다. 워밍업을 두고 출력을 `/dev/null`로 보냅니다.
- 병목이 아닌 곳을 `unsafe`로 최적화합니다. 얻는 것 없이 안전성만 잃습니다.

`cargo bloat`으로 들여다본 의존성 목록은 성능만이 아니라 보안 관점에서도 다시 볼 대상입니다. 다음 장에서는 의존성을 고르고 줄이고 감사하는 방법을 다룹니다.

## 보안과 의존성 관리

`logsift`는 사용자의 시스템에서 사용자의 권한으로 돌아갑니다. 그래서 보안은 두 층으로 나눠 봐야 합니다. 하나는 남이 만든 코드, 곧 의존성(dependency)을 들여오는 공급망 쪽입니다. 다른 하나는 `logsift` 자신이 경로와 비밀값을 다루는 방식입니다. 이 장은 두 층을 차례로 다루고, 마지막에 사용자가 검증할 수 있는 바이너리를 내놓는 방법을 짧게 짚습니다.

### 의존성 고르기와 줄이기

크레이트를 추가하기 전에 몇 가지를 확인합니다. 최근 릴리스가 있는지, 이슈와 PR에 응답하는지가 유지보수 상태를 보여 줍니다. crates.io의 다운로드 추이는 실제로 많이 쓰이는지 가늠하는 보조 지표입니다. unsafe를 얼마나 쓰는지, 전이 의존성을 몇 개나 끌고 오는지도 봅니다. npm이나 PyPI에서와 마찬가지로, 작은 기능 하나 때문에 의존성 수십 개를 들이는 일을 피하는 것이 목표입니다.

현황은 `cargo tree`로 봅니다.

```bash
cargo tree -d               # 같은 크레이트의 여러 버전이 섞인 곳
cargo tree -i regex-syntax  # 이 크레이트를 누가 끌어오는지 역방향 추적
```

기본 기능(default features)을 끄고 필요한 기능만 켜면 의존성이 줄어듭니다. 공격 표면도 컴파일 시간도 함께 줄어듭니다.

```toml
[dependencies]
reqwest = { version = "0", default-features = false, features = ["rustls-tls", "blocking"] }  # 버전 확인 필요
```

### 감사 도구와 잠금 파일

`cargo audit`는 `Cargo.lock`에 적힌 버전을 RustSec 권고 DB와 대조해 알려진 취약점을 알려 줍니다. `cargo deny`는 범위가 더 넓습니다. 권고(advisories), 라이선스, 중복 버전, 출처(sources)를 `deny.toml` 정책에 따라 검사합니다.

```toml
# deny.toml (일부)
[licenses]
allow = ["MIT", "Apache-2.0"]

[bans]
multiple-versions = "warn"  # 중복 버전은 경고만

[sources]
unknown-registry = "deny"   # crates.io 밖 레지스트리 차단
unknown-git = "deny"
```

`cargo vet`와 `cargo-crev`는 사람이 코드를 검토한 기록을 남기고 공유하는 방식입니다. 팀 규모가 커지면 검토해 볼 만합니다.

라이브러리와 달리 바이너리 프로젝트는 `Cargo.lock`을 저장소에 커밋합니다. 그래야 CI와 다른 개발자, 사용자가 감사를 통과한 것과 같은 의존성 버전으로 빌드합니다. 빌드할 때는 `cargo build --locked`, 설치를 안내할 때는 `cargo install --locked logsift`를 씁니다. `--locked`는 잠금 파일과 맞지 않으면 버전을 새로 고르지 않고 실패하므로, 모르는 사이에 의존성이 바뀌지 않습니다.

### CLI 고유의 위험

경로 탈출은 사용자 입력이나 설정으로 받은 경로를 기준 디렉터리와 합칠 때 생깁니다. `../../etc/passwd`나 절대 경로가 들어오면 `join`의 결과가 기준 밖을 가리킵니다. 정규화한 뒤 접두사를 검사합니다.

```rust
use std::path::{Path, PathBuf};

fn resolve_within(base: &Path, input: &Path) -> Result<PathBuf, SiftError> {
    let base = base.canonicalize()?;
    // canonicalize는 `..`와 심볼릭 링크를 풀어 실제 경로를 돌려줌
    let full = base.join(input).canonicalize()?;
    if !full.starts_with(&base) {
        return Err(SiftError::PathOutsideBase(full));
    }
    Ok(full)
}
```

`canonicalize`는 존재하는 경로에만 동작합니다. 검사한 뒤 실제로 열기 전에 심볼릭 링크가 바뀌는 경쟁도 남아 있으므로, 이 검사만으로 모든 경우를 막지는 못합니다.

임시 파일을 `/tmp/logsift.tmp`처럼 예측 가능한 이름으로 만들면, 다른 사용자가 같은 이름의 심볼릭 링크를 먼저 만들어 두는 공격에 노출됩니다. `tempfile` 크레이트는 임의 이름과 배타적 생성으로 이 경쟁을 피합니다. 원자적 교체 기법은 s04에서 다뤘습니다.

API 토큰 같은 비밀값은 `--token` 옵션으로 받지 않습니다. 명령줄 인자는 `ps` 같은 프로세스 목록에 보이고 셸 기록에도 남습니다. 대신 표준 입력, 환경 변수, 권한이 제한된 파일로 받습니다. 받은 값은 `secrecy`로 감싸 `Debug` 출력이나 로그(s06)에 찍히지 않게 합니다.

```rust
use secrecy::{ExposeSecret, SecretString};

// LOGSIFT_TOKEN 환경 변수에서 읽기
let token = SecretString::from(std::env::var("LOGSIFT_TOKEN")?);
// 실제로 쓰는 지점에서만 꺼냄
client.bearer_auth(token.expose_secret());
```

환경 변수도 같은 사용자의 다른 프로세스에게는 보일 수 있으므로, 민감도가 높으면 표준 입력이나 파일 쪽이 낫습니다. 비밀이 담긴 파일을 만들 때는 Unix에서 소유자만 읽도록 권한을 지정합니다.

```rust
use std::fs::OpenOptions;
#[cfg(unix)]
use std::os::unix::fs::OpenOptionsExt;

let mut opts = OpenOptions::new();
opts.write(true).create_new(true);
#[cfg(unix)]
opts.mode(0o600); // 소유자 읽기·쓰기만
let file = opts.open(&path)?;
```

Windows는 권한 모델이 ACL 기반이라 이 방식이 통하지 않습니다. 사용자 프로필 아래 디렉터리에 두는 것으로 대신하는 경우가 많습니다.

### 검증할 수 있는 배포물

s09의 자가 업데이트가 검증하는 서명은 개인 키가 안전해야 의미가 있습니다. 개인 키는 저장소에 두지 않고 CI 비밀 저장소나 하드웨어 키에 보관합니다. 유출에 대비해 키 교체 절차와 새 공개키를 배포하는 경로를 미리 정해 둡니다. SBOM은 `cargo-cyclonedx` 같은 도구로 만들어 릴리스에 첨부합니다. 그러면 사용자가 바이너리에 어떤 크레이트가 들어갔는지 확인할 수 있습니다.

재현 가능한 빌드는 같은 소스에서 같은 바이너리가 나오게 하는 목표입니다. 출발점은 `--locked`로 잠긴 의존성, `rust-toolchain.toml`로 고정한 툴체인, 그리고 빌드 경로처럼 결과물에 스며드는 환경 차이를 줄이는 일입니다. 완전한 재현성은 이보다 손이 많이 가므로 필요에 따라 단계적으로 접근합니다.

로그 줄 파서처럼 외부 입력을 직접 받는 함수는 `cargo-fuzz`로 퍼징해 볼 만합니다. 임의 바이트를 넣어 패닉이나 무한 루프를 찾습니다(nightly 툴체인 필요 여부는 확인 필요).

```rust
// fuzz/fuzz_targets/parse_line.rs
#![no_main]
use libfuzzer_sys::fuzz_target;

fuzz_target!(|data: &[u8]| {
    let _ = logsift::parse_line(data); // 패닉만 없으면 통과
});
```

### 흔한 실수

- 바이너리 프로젝트에서 `Cargo.lock`을 `.gitignore`에 넣습니다. 감사한 버전과 실제로 빌드되는 버전이 달라집니다.
- `--token` 옵션으로 비밀값을 받습니다. 프로세스 목록과 셸 기록에 그대로 남습니다.
- `cargo audit` 경고를 무시 목록에 넣고 이유와 재검토 시점을 적지 않은 채 방치합니다.
- 기본 기능을 그대로 켜 둬서 쓰지 않는 TLS 구현이나 압축 라이브러리까지 끌어옵니다.
- 경로를 문자열로 `..` 포함 여부만 검사합니다. 절대 경로와 심볼릭 링크를 놓칩니다.

이 장의 감사 도구는 한 번 돌리고 끝나는 것이 아닙니다. 다음 장에서는 이 검사들을 PR마다 CI에서 돌리고, 의존성 자동 업데이트와 릴리스 절차로 엮어 운영하는 방법을 다룹니다.

## 유지보수와 릴리스 운영

첫 릴리스를 내면 `logsift`는 누군가의 셸 스크립트와 CI 파이프라인 안에서 돌기 시작합니다. 그때부터 도구의 동작은 사용자와 맺은 계약이 되고, 유지보수란 이 계약을 버전 번호와 절차로 관리하는 일입니다.

### CLI의 공개 API와 시맨틱 버저닝

라이브러리의 공개 API는 함수 시그니처이지만, CLI에서는 사용자가 기대는 바깥 동작 전부가 공개 API입니다. 플래그·옵션·위치 인자·하위 명령 이름, 기계용 출력 형식(`--json`), 종료 코드, 설정 파일 형식, 환경 변수 이름이 여기에 들어갑니다. 이 중 하나라도 호환되지 않게 바꾸면 메이저 버전을 올립니다.

사람용 출력 문구까지 고정하면 메시지 하나 다듬는 데도 메이저 버전이 필요해집니다. 그래서 "사람용 출력은 안정성을 약속하지 않고, 자동화는 `--json`과 종료 코드에만 기대라"고 문서에 밝혀 두는 방식이 실용적입니다. 7장의 스냅샷 테스트는 이 경계를 지키는 장치로 쓸 수 있습니다. `--json` 스냅샷에 차이가 생기면 공개 API가 바뀌었다는 신호입니다.

1.0 이전에는 Cargo 관례상 `0.x`의 마이너 변경(예: `0.3` → `0.4`)을 깨지는 변경으로 취급합니다. 그렇다고 0.x 기간을 오래 끌면 사용자가 무엇을 믿어도 되는지 알 수 없으므로, 출력 형식이 안정되면 1.0으로 올립니다.

### 플래그 폐기 절차

이름을 바꿀 때는 옛 이름을 바로 지우지 않습니다. 새 이름을 도입하고, 옛 이름은 도움말에서 숨긴 채 받아 주면서 표준 오류에 경고를 내고, 변경 기록에 제거 예정을 적은 뒤 다음 메이저 버전에서 지웁니다. clap의 `alias`는 경고 없이 조용히 받아 주므로, 경고를 내려면 옛 이름을 숨긴 별도 옵션으로 두는 편이 낫습니다.

아래 예시는 설명을 위해 가정한 경우입니다. 출력 줄 수를 제한하는 가상의 옵션 `--count`를 `--limit`로 바꾼다고 해 봅니다(2장에서 정의한 실제 옵션이 아닙니다).

```rust
// 가상의 예: --count를 --limit로 바꾸는 경우
#[derive(clap::Args)]
pub struct OutputArgs {
    /// 출력할 최대 줄 수
    #[arg(long)]
    pub limit: Option<usize>,
    /// 폐기 예정: --limit를 쓰세요
    #[arg(long = "count", hide = true)]
    pub count: Option<usize>,
}

impl OutputArgs {
    pub fn limit(&self) -> Option<usize> {
        if self.count.is_some() {
            eprintln!("경고: --count는 다음 메이저 버전에서 제거됩니다. --limit를 쓰세요.");
        }
        // 새 이름을 우선
        self.limit.or(self.count)
    }
}
```

### MSRV와 변경 기록

MSRV(최소 지원 Rust 버전)는 `Cargo.toml`의 `rust-version` 필드에 적습니다. 의존성을 올리다 보면 그 크레이트가 요구하는 Rust 버전 때문에 MSRV가 모르는 사이 올라가므로, CI에서 MSRV 툴체인으로도 빌드해 확인합니다. MSRV를 올리는 일을 마이너로 볼지 메이저로 볼지는 프로젝트마다 다르니 README에 정책으로 적어 둡니다.

```toml
[package]
name = "logsift"
rust-version = "1.80"  # 예시 값, 실제 MSRV는 확인 필요
```

변경 기록은 Keep a Changelog 형식을 따르면 읽는 사람이 찾기 쉽습니다. 맨 위에 `Unreleased` 절을 두고 Added, Changed, Deprecated, Removed, Fixed, Security로 나눕니다. 커밋 메시지를 Conventional Commits(`feat:`, `fix:` 등) 관례로 쓰면 `git-cliff`가 커밋 이력에서 이 형식의 초안을 만들어 줍니다. 초안은 다듬어야 하지만, 릴리스 직전에 기억을 더듬어 몰아 쓰는 것보다 빠지는 항목이 적습니다.

### 릴리스 자동화와 CI

`cargo-release`는 로컬에서 버전 올리기, 커밋, 태그, 게시를 한 명령으로 묶습니다. `release-plz`는 기본 브랜치에 커밋이 쌓이면 버전과 변경 기록을 갱신한 "릴리스 PR"을 자동으로 열고, 그 PR을 병합하면 태그를 붙입니다. 어느 쪽이든 태그 푸시가 10장에서 구성한 배포 파이프라인을 깨우는 연결 고리입니다.

PR마다 도는 검사는 짧고 엄격하게 둡니다.

```yaml
on: pull_request
jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4  # 버전 확인 필요
      - uses: dtolnay/rust-toolchain@stable  # 버전 확인 필요
        with:
          components: rustfmt, clippy
      - run: cargo fmt --check
      - run: cargo clippy --all-targets -- -D warnings
      - run: cargo test --locked
      - run: cargo install cargo-audit --locked && cargo audit
```

Dependabot이나 Renovate를 켜면 `Cargo.lock`과 GitHub Actions 버전을 올리는 PR이 정기적으로 올라옵니다. 작은 업데이트는 묶어서 받고, 위 CI가 통과한 것만 병합합니다. 감사 도구 설정의 세부는 12장에서 다뤘습니다.

### 버그 보고 받기

재현 가능한 보고를 받으려면 `--version`부터 충분해야 합니다. `build.rs`에서 커밋 해시와 타깃을 환경 변수로 넘기고 clap의 `long_version`으로 보여 줍니다. `vergen`이나 `built` 크레이트가 이 작업을 대신해 줍니다(세부 API는 확인 필요).

```rust
// build.rs에서 cargo:rustc-env=LOGSIFT_GIT_HASH=... 로 넘긴 값
const LONG_VERSION: &str = concat!(
    env!("CARGO_PKG_VERSION"), "\ncommit: ", env!("LOGSIFT_GIT_HASH"),
    "\ntarget: ", env!("LOGSIFT_TARGET"),
);

#[derive(clap::Parser)]
#[command(version, long_version = LONG_VERSION)]
pub struct Cli { /* ... */ }
```

이슈 템플릿에는 `logsift --version` 출력, OS, 실행한 명령, `-v`를 붙인 로그, 필요하면 `RUST_BACKTRACE=1` 결과를 칸으로 만들어 둡니다. 패키지 관리자로 설치했는지도 묻습니다. 9장에서 본 것처럼 그 경우 자가 업데이트 경로가 다르기 때문입니다.

### 흔한 실수

- 사람용 출력 문구의 안정성 범위를 밝히지 않아, 사용자가 그 문구를 `grep`으로 파싱하다가 작은 수정에도 스크립트가 깨집니다.
- 경고 기간 없이 플래그를 지우거나 이름을 바꿉니다.
- `rust-version`을 적지 않거나, 적어 놓고 CI에서 그 버전으로 빌드하지 않습니다.
- 변경 기록을 릴리스 직전에 몰아 써서 폐기 예고와 보안 수정이 빠집니다.
- 의존성 자동 업데이트 PR을 CI 결과와 변경 내용을 보지 않고 병합합니다.

### 릴리스 전 체크리스트

- 1장: `main.rs`는 얇고 로직은 `lib.rs`에 있습니다.
- 2장: 인자 우선순위(명령줄 > 환경 변수 > 설정 파일 > 기본값)가 지켜집니다.
- 3장: `SiftError`별 종료 코드가 문서와 일치합니다.
- 4장: `-`로 표준 입력을 받고, 파이프가 닫혀도 조용히 끝납니다.
- 5장: 병렬 처리 중 Ctrl-C에 깔끔하게 멈추고 출력 순서가 정해져 있습니다.
- 6장: 진단은 표준 오류로만 나가고 `-v`/`-q`가 동작합니다.
- 7장: 출력과 종료 코드를 스냅샷과 통합 테스트로 고정했습니다.
- 8장: `NO_COLOR`와 `--color`를 따르고, 터미널이 아니면 진행 표시를 끕니다.
- 9장: 자가 업데이트가 서명을 검증하고, 패키지 관리자 설치에서는 꺼집니다.
- 10장: 모든 타깃 아티팩트와 자동 완성, man 페이지가 릴리스에 실립니다.
- 11장: 대표 입력으로 측정한 결과가 이전 릴리스보다 나빠지지 않았습니다.
- 12장: `cargo audit`와 `cargo deny`가 통과하고 `Cargo.lock`이 커밋되어 있습니다.
- 13장: 변경 기록과 버전 번호가 공개 API 변경 범위와 맞습니다.

