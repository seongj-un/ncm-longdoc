# Rust로 만드는 CLI 도구 개발 실무 핸드북

## 1장. Rust로 CLI를 만드는 이유와 프로젝트 시작

### Rust를 고르는 이유와 대가

CLI 도구는 사용자 컴퓨터에서 실행되므로 설치가 단순하고 바로 뜨는 것이 중요합니다. Rust는 이 두 조건에 잘 맞습니다. 빌드 결과가 단일 바이너리여서 Python이나 Node.js처럼 런타임을 따로 설치하게 할 필요가 없습니다. 인터프리터나 VM이 없으니 시작이 빠르고, 셸 스크립트 안에서 짧게 여러 번 호출되는 도구에서 이 차이가 체감됩니다. 무엇보다 타입과 소유권 검사가 컴파일 시점에 오류를 잡아 줍니다. 동적 언어에서 실행해 봐야 드러나던 `None` 접근이나 잘못된 타입 전달을 빌드 단계에서 막습니다. Go도 단일 바이너리와 빠른 시작을 주지만, Rust는 `Option`과 `Result`로 값이 없거나 실패할 수 있는 경우를 타입에 드러내 처리 누락을 컴파일러가 지적하게 합니다.

대가도 분명합니다. 컴파일이 Go보다 눈에 띄게 느리고, 의존성이 늘수록 첫 빌드 시간이 길어집니다. 소유권 규칙과 생태계 관례(어떤 크레이트를 고를지, 오류를 어떻게 나눌지)를 익히는 데도 시간이 듭니다. 이 문서는 그 관례를 장마다 하나씩 정리합니다.

### 예제 도구 `logscan`

문서 전체는 가상 CLI `logscan` 하나를 키워 가며 설명합니다. `logscan`은 로그 파일을 읽어 패턴을 찾고 통계를 내는 도구입니다. 각 장은 이 도구에 기능 하나를 붙이는 관점으로 예를 듭니다.

### 프로젝트 만들기와 `lib.rs`/`main.rs` 분리

먼저 용어를 정리합니다. Cargo가 관리하는 단위, 곧 `Cargo.toml` 하나가 기술하는 단위가 패키지입니다. 크레이트는 컴파일 단위이고, 한 패키지 안에 라이브러리 크레이트 하나와 바이너리 크레이트 여럿이 들어갈 수 있습니다.

```bash
cargo new logscan
cd logscan
touch src/lib.rs
cargo run
```

`cargo new`는 `src/main.rs`만 만듭니다. 여기에 `src/lib.rs`를 더해 핵심 로직은 라이브러리 크레이트에, 진입점은 바이너리 크레이트에 둡니다. 두 파일이 함께 있으면 Cargo가 따로 설정하지 않아도 둘을 같은 패키지의 크레이트로 인식하고, `main.rs`에서는 패키지 이름(`logscan::`)으로 라이브러리를 부릅니다.

```rust
// src/lib.rs
pub fn count_matches(text: &str, pattern: &str) -> usize {
    text.lines().filter(|line| line.contains(pattern)).count()
}

// src/main.rs
fn main() {
    let sample = "INFO start\nERROR disk full\nINFO done";
    let n = logscan::count_matches(sample, "ERROR");
    println!("{n}");
}
```

`main.rs`는 입력을 받아 라이브러리를 호출하고 결과를 출력하는 일만 합니다. 이렇게 나누면 로직을 프로세스 실행 없이 함수 단위로 테스트할 수 있고, 다른 도구가 같은 로직을 크레이트로 가져다 쓸 수 있습니다. 인자 파싱은 2장, `main`의 반환 타입과 종료 코드는 3장, 테스트 작성은 7장에서 다룹니다.

### 디렉터리 구조와 `Cargo.toml`

기본 배치는 다음과 같습니다.

```text
logscan/
├── Cargo.toml
├── Cargo.lock
├── src/
│   ├── lib.rs
│   └── main.rs
└── tests/
```

`tests/`에는 통합 테스트가 들어가고, 빌드 산출물은 `target/`에 쌓입니다. `cargo new`가 만든 `.gitignore`는 `target/`을 이미 제외합니다. `Cargo.lock`을 어떻게 관리할지는 12장에서 설명합니다.

```toml
[package]
name = "logscan"
version = "0.1.0"
edition = "2021"  # 최신 edition 확인 필요
description = "Scan log files for patterns and statistics"
license = "MIT OR Apache-2.0"

[dependencies]
regex = "1"  # 버전 확인 필요
```

`edition`은 언어 문법과 기본 동작을 정합니다. 빠뜨리면 Cargo가 가장 오래된 edition을 적용하므로 반드시 적습니다. 의존성 버전은 메이저만 적어 Cargo가 호환되는 최신 버전을 고르게 합니다.

### 워크스페이스는 언제 쓰는가

워크스페이스는 여러 패키지를 하나의 `Cargo.lock`과 `target/` 디렉터리로 묶습니다. 라이브러리를 별도 크레이트로 배포하거나 여러 도구가 같은 코드를 공유해야 할 때 씁니다. 작은 CLI는 단일 패키지로 시작하고, 분리할 이유가 실제로 생겼을 때 옮겨도 늦지 않습니다. `lib.rs`/`main.rs`를 처음부터 나눠 두면 이 이전도 간단합니다.

### 흔한 실수

- `main.rs`에 로직을 몰아넣어 테스트하려면 바이너리를 실행해야 하는 구조
- 필요가 생기기 전에 워크스페이스부터 도입해 구조만 복잡해지는 경우
- `Cargo.toml`에서 `edition`을 빠뜨려 예상과 다른 문법 규칙이 적용되는 경우
- "크레이트"와 "패키지"를 섞어 써서 팀 안에서 의미가 어긋나는 경우

## 2장. 인자 파싱(clap)과 설정 파일

1장에서 만든 `logscan`의 `main.rs`는 아직 아무 인자도 받지 않습니다. 이 장에서는 clap으로 명령줄 인터페이스를 선언하고, 설정 파일과 환경 변수를 더해 값의 출처를 예측할 수 있는 구조를 만듭니다.

### clap derive API로 인터페이스 선언하기

clap의 derive API는 구조체와 열거형에 속성을 붙여 인터페이스를 타입으로 표현합니다. 파싱, 검증, `--help` 생성이 한 정의에 모이므로 플래그를 추가할 때 고칠 곳이 하나뿐입니다.

```toml
[dependencies]
clap = { version = "4", features = ["derive", "env"] }  # 버전 확인 필요
serde = { version = "1", features = ["derive"] }        # 버전 확인 필요
toml = "0"                                              # 버전 확인 필요
directories = "5"                                       # 버전 확인 필요
```

```rust
use clap::{Args, Parser, Subcommand, ValueEnum};
use std::path::PathBuf;

/// 로그 파일에서 패턴을 찾고 통계를 냅니다.
#[derive(Parser)]
#[command(version, about)]
struct Cli {
    /// 설정 파일 경로
    #[arg(long, global = true, env = "LOGSCAN_CONFIG")]
    config: Option<PathBuf>,
    #[command(subcommand)]
    command: Command,
}

#[derive(Subcommand)]
enum Command {
    /// 패턴과 일치하는 줄을 출력합니다
    Search(SearchArgs),
    Stats { files: Vec<PathBuf> },
}

#[derive(Args)]
struct SearchArgs {
    pattern: String,
    files: Vec<PathBuf>,
    #[arg(long, value_enum, env = "LOGSCAN_FORMAT")]
    format: Option<Format>,
    #[arg(long, value_parser = clap::value_parser!(u32).range(1..))]
    max_count: Option<u32>,
}

#[derive(Clone, Copy, ValueEnum, serde::Deserialize)]
#[serde(rename_all = "lowercase")]
enum Format { Text, Json }
```

`#[command(version, about)]`만 붙여도 clap은 `--help`와 `--version`을 만들고, doc 주석을 그대로 도움말 문장으로 씁니다. `ValueEnum`은 고정된 선택지를 열거형으로 받아 잘못된 값을 파싱 단계에서 거부하고, 가능한 값 목록을 도움말에 보여 줍니다. `value_parser`로 범위 검사까지 파싱 단계에 두면 이후 코드는 검증된 값만 다룹니다.

`env` 속성은 옵션을 환경 변수와 연결하며, clap의 `env` 기능 플래그를 켜야 컴파일됩니다. 환경 변수 이름에는 `LOGSCAN_`처럼 도구 이름 접두사를 붙여 다른 프로그램과 겹치지 않게 합니다.

### 설정 파일 읽기

자주 쓰는 값은 설정 파일에 둡니다. serde의 `Deserialize`와 toml 크레이트로 파일을 구조체에 바로 읽어 들입니다.

```rust
#[derive(Default, serde::Deserialize)]
#[serde(default, deny_unknown_fields)]
struct FileConfig {
    format: Option<Format>,
    max_count: Option<u32>,
}

fn load_file(path: &std::path::Path) -> anyhow::Result<FileConfig> {
    match std::fs::read_to_string(path) {
        Ok(s) => Ok(toml::from_str(&s)?),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(FileConfig::default()),
        Err(e) => Err(e.into()),
    }
}
```

`#[serde(default)]`는 빠진 키를 기본값으로 채우고, `deny_unknown_fields`는 오타 난 키를 조용히 무시하지 않고 오류로 알립니다. 설정 파일이 없는 상황은 정상이므로 기본값으로 진행합니다. 읽기 실패와 파싱 실패는 여기서 `?`로 넘기기만 하고, 사용자에게 보일 메시지와 종료 코드는 3장에서 정합니다.

### 우선순위와 병합 지점

값의 우선순위는 "기본값 < 설정 파일 < 환경 변수 < 명령줄"로 고정합니다. 환경 변수와 명령줄 사이의 순서는 clap의 `env` 속성이 이미 처리하므로, 남은 일은 그 결과와 설정 파일, 기본값을 합치는 것입니다. 양쪽 필드를 `Option`으로 두면 "값이 주어지지 않음"과 "기본값"을 구분할 수 있습니다.

```rust
struct Settings { format: Format, max_count: Option<u32> }

fn resolve(args: &SearchArgs, file: FileConfig) -> Settings {
    Settings {
        format: args.format.or(file.format).unwrap_or(Format::Text),
        max_count: args.max_count.or(file.max_count),
    }
}
```

병합은 이 함수 하나에서만 합니다. `unwrap_or`를 여러 곳에 흩어 두면 어느 값이 이겼는지 추적하기 어렵습니다. 병합 결과인 `Settings`만 `lib.rs`로 넘기면 라이브러리는 값의 출처를 몰라도 됩니다.

### 설정 파일 위치

설정 파일 경로는 OS 관례를 따릅니다. Linux는 XDG Base Directory 관례에 따라 `$XDG_CONFIG_HOME`(없으면 `~/.config`) 아래를 쓰고, macOS와 Windows는 각자의 사용자 설정 디렉터리를 씁니다. 이 계산은 directories 크레이트의 `ProjectDirs`에 맡깁니다.

```rust
fn config_path(cli: &Cli) -> Option<PathBuf> {
    cli.config.clone().or_else(|| {
        directories::ProjectDirs::from("", "", "logscan")
            .map(|d| d.config_dir().join("config.toml"))
    })
}
```

`--config` 옵션이나 `LOGSCAN_CONFIG` 환경 변수가 있으면 기본 경로보다 먼저 씁니다. 입력 파일과 stdin을 다루는 방식은 4장에서 이어집니다.

### 흔한 실수

- 우선순위 처리를 여러 함수에 흩어 두어 같은 옵션이 경로마다 다르게 동작함
- `env` 속성을 쓰면서 clap의 `env` 기능 플래그를 켜지 않아 컴파일 오류가 남
- 설정 파일이 없을 때 오류로 종료해 처음 쓰는 사용자가 바로 막힘
- `~/.config/logscan`처럼 경로를 하드코딩해 macOS와 Windows에서 엉뚱한 위치를 찾음

## 3장. 오류 처리(thiserror, anyhow)와 종료 코드

`logscan`은 이제 인자와 설정을 읽지만, 파일이 없거나 패턴이 잘못됐을 때 무엇을 보여 주고 어떤 종료 코드로 끝낼지는 아직 정하지 않았습니다. 이 장은 오류를 계층별로 나눠 다룹니다.

### 계층마다 다른 도구

`lib.rs`의 호출자는 오류 종류를 보고 분기해야 합니다. 그래서 라이브러리 계층은 thiserror로 매칭 가능한 열거형 오류를 정의합니다. `main.rs`는 사람에게 맥락을 보여 주는 것이 목적이므로 anyhow로 오류를 감싸며 맥락을 쌓습니다. 라이브러리 공개 API에 `anyhow::Error`를 노출하면 호출자가 `match`로 분기할 수 없으니 피합니다.

```rust
use std::path::PathBuf;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum ScanError {
    #[error("invalid pattern `{pattern}`")]
    InvalidPattern {
        pattern: String,
        #[source]
        source: regex::Error,
    },
    #[error("cannot open input `{}`", path.display())]
    OpenInput {
        path: PathBuf,
        #[source]
        source: std::io::Error,
    },
    #[error("invalid config value: {0}")]
    Config(String),
}
```

`#[error]`는 `Display` 구현을, `#[source]`는 원인 체인을 만듭니다. 변환에 맥락이 필요 없으면 `#[from]`을 붙여 `?`가 `From`으로 자동 변환하게 합니다. 바이너리 계층에서는 `ScanError`가 `?`를 거쳐 `anyhow::Error`로 바뀝니다. 파일 열기 같은 I/O 세부는 4장에서 다루고, 여기서는 I/O 오류를 오류 타입에 담는 방식만 봅니다.

맥락은 `context`와 `with_context`로 붙입니다. 맥락 문자열이 고정이면 `context`, `format!`처럼 문자열을 만드는 비용이 있으면 실패할 때만 실행되는 `with_context`를 씁니다. 아래 `run`은 2장의 `config_path`, `load_file`, `resolve`를 그대로 씁니다.

```rust
use anyhow::{Context, Result};

fn run(cli: Cli) -> Result<()> {
    let file = match config_path(&cli) {
        Some(path) => load_file(&path).context("failed to load configuration")?,
        None => FileConfig::default(),
    };
    match &cli.command {
        Command::Search(args) => {
            let settings = resolve(args, file);
            for path in &args.files {
                logscan::scan_file(path, &args.pattern, &settings)
                    .with_context(|| format!("while scanning {}", path.display()))?;
            }
        }
        Command::Stats { .. } => { /* 통계 서브커맨드 */ }
    }
    Ok(())
}
```

### main에서 종료 코드로 매핑

오류를 종료 코드로 바꾸는 지점은 `main` 한 곳에 모읍니다. 실제 작업은 `run()`이 `anyhow::Result<()>`로 돌려주고, `main`은 `std::process::ExitCode`를 반환합니다. 도메인 오류별로 코드를 나누려면 `downcast_ref`로 원래 타입을 확인합니다.

```rust
use std::process::ExitCode;

fn main() -> ExitCode {
    let cli = Cli::parse();
    match run(cli) {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            eprintln!("logscan: error: {err:#}");
            match err.downcast_ref::<logscan::ScanError>() {
                Some(logscan::ScanError::Config(_)) => ExitCode::from(3),
                _ => ExitCode::FAILURE,
            }
        }
    }
}
```

`std::process::exit`는 소멸자를 실행하지 않습니다. 버퍼에 남은 출력이 비워지지 않을 수 있으니 `main`에서 `ExitCode`를 반환하는 쪽이 안전합니다.

### 종료 코드 체계 고르기

가장 단순한 관례는 성공 0, 일반 실패 1이고, 사용법 오류는 clap 기본 동작에 맞춥니다(clap의 사용법 오류 종료 코드 값은 확인 필요). 더 세분하려면 BSD의 sysexits 관례를 참고합니다. `EX_USAGE`, `EX_DATAERR`, `EX_NOINPUT`, `EX_IOERR`, `EX_CONFIG` 같은 이름이 있습니다(구체 숫자는 확인 필요). grep처럼 "일치 없음"을 오류와 다른 코드로 구분하는 선택지도 있습니다. 스크립트는 종료 코드에 의존하므로, 한 번 정한 체계는 공개 인터페이스로 취급합니다. 호환성 정책은 13장에서 다룹니다.

### 사용자에게 보이는 메시지

오류는 표준 오류(stderr)에 `logscan: error: ...`처럼 도구 이름을 접두어로 붙여 씁니다. `{:#}`는 원인 체인을 한 줄에 `: `로 이어 붙이고, `{:?}`는 여러 줄로 원인 목록을 보여 줍니다. 사람에게는 `{:#}`가 보통 적당합니다. 무엇이 잘못됐는지와 함께 고치는 방법을 한 줄 힌트로 덧붙이고, 구조체의 `Debug` 표현을 그대로 노출하지 않습니다. 메시지 색상은 8장에서 다룹니다.

### panic과의 구분

`unwrap`과 `expect`는 불변식 위반, 곧 프로그램 버그에만 씁니다. 사용자 입력, 파일, 환경에서 오는 예상 가능한 실패는 모두 `Result`로 흘려보냅니다. panic은 일반 오류와 다른 종료 코드로 끝나므로(구체 값은 확인 필요) 스크립트가 두 경우를 구별할 수 있습니다. `RUST_BACKTRACE`와 진단 정보 출력은 6장에서 이어집니다.

### 흔한 실수

- 라이브러리 함수가 `anyhow::Result`를 반환해 호출자가 분기하지 못함
- 맥락 없이 `?`만 연쇄해 "No such file or directory"만 출력
- 오류 메시지를 stdout에 출력해 파이프라인 결과를 오염시킴
- 모든 실패를 같은 종료 코드로 처리하거나 `process::exit`를 남용
- 사용자 입력 오류에 `unwrap`을 써서 panic으로 끝남

## 4장. 파일과 표준 입출력 다루기

3장에서 정한 오류 구조 위에, 이제 `logscan`이 실제로 데이터를 읽고 쓰는 부분을 만듭니다. Rust 표준 라이브러리의 기본값은 파이프라인 도구에 맞지 않습니다. `File`은 버퍼링하지 않고, `println!`은 호출마다 stdout 잠금을 잡으며, 파이프가 닫히면 panic합니다. 이 기본값을 그대로 두면 큰 로그에서 느리고 `| head` 뒤에서 비정상 종료합니다.

### 입력: 파일과 stdin을 같은 인터페이스로

Unix 도구는 인자가 `-`이거나 없으면 표준 입력(stdin)을 읽는 관례를 따릅니다. 입력을 여는 함수가 `Box<dyn BufRead>`를 반환하면 호출하는 쪽은 출처를 신경 쓰지 않습니다. 파일은 `BufReader`로 감싸고, `stdin().lock()`은 이미 버퍼링된 `BufRead`이므로 그대로 씁니다. 출력은 `stdout().lock()`을 한 번만 잡고 `BufWriter`로 감싼 뒤 `writeln!`으로 씁니다.

```rust
use std::fs::File;
use std::io::{self, BufRead, BufReader, BufWriter, Write};
use std::path::Path;
use anyhow::{Context, Result};

fn open_input(path: Option<&Path>) -> Result<Box<dyn BufRead>> {
    match path {
        None => Ok(Box::new(io::stdin().lock())),
        Some(p) if p.as_os_str() == "-" => Ok(Box::new(io::stdin().lock())),
        Some(p) => {
            let f = File::open(p)
                .with_context(|| format!("cannot open {}", p.display()))?;
            Ok(Box::new(BufReader::new(f)))
        }
    }
}

fn scan(mut input: Box<dyn BufRead>, pattern: &[u8]) -> io::Result<()> {
    let mut out = BufWriter::new(io::stdout().lock());
    let mut buf = Vec::new();
    while input.read_until(b'\n', &mut buf)? > 0 {
        if buf.windows(pattern.len()).any(|w| w == pattern) {
            out.write_all(&buf)?;
        }
        buf.clear();
    }
    out.flush()
}
```

마지막 `flush()`는 생략하지 않습니다. `BufWriter`가 Drop될 때 일어나는 flush는 오류를 조용히 버리므로, 디스크가 가득 찬 상황을 놓칩니다.

### 파이프가 닫힐 때

`logscan app.log | head`에서 `head`가 먼저 끝나면 이후 쓰기는 `ErrorKind::BrokenPipe`를 반환합니다. 소비자가 더 원하지 않는다는 신호이므로 정상 종료로 처리합니다. `run()`이 돌려준 오류를 `downcast_ref::<io::Error>()`로 확인해 `kind()`가 `BrokenPipe`이면 성공으로 끝내고, 나머지는 3장의 종료 코드 매핑으로 넘깁니다. `println!`은 이 오류에서 panic하므로 대량 출력 경로에서는 쓰지 않습니다.

### 경로와 비 UTF-8

파일 이름은 UTF-8이라는 보장이 없습니다. 명령줄 경로는 `String`이 아니라 `PathBuf`로 받고(clap도 `PathBuf` 타입 인자를 지원합니다), 화면에는 `Path::display()`로 보여 줍니다. `to_str().unwrap()`은 특이한 파일 이름 하나로 도구 전체를 멈춥니다. 로그 내용도 마찬가지이므로 위 예제는 `read_line` 대신 `read_until`로 바이트를 읽고, 사람에게 보여 줄 때만 `String::from_utf8_lossy`로 바꿉니다.

### 원자적 파일 쓰기

`--output` 파일을 직접 덮어쓰다 중간에 실패하면 반쯤 쓴 파일이 남습니다. 같은 디렉터리에 임시 파일을 만들어 다 쓰고, flush와 `sync_all` 뒤 `rename`으로 교체합니다. tempfile 크레이트의 `NamedTempFile::new_in(dir)`과 `persist(target)`가 이 순서를 대신합니다. 다른 파일 시스템 사이의 rename은 실패하므로 임시 파일을 시스템 임시 디렉터리에 두지 않습니다.

### 큰 파일 스트리밍

`read_to_string`으로 수 GB 로그를 통째로 읽으면 메모리가 바닥납니다. 한 줄씩 처리하되, `lines()`는 줄마다 새 `String`을 할당하므로 위 예제처럼 버퍼 하나를 `clear()`하며 재사용합니다.

여러 파일을 동시에 처리하는 구조는 5장에서 다룹니다.

### 흔한 실수

- 반복문 안에서 `println!`을 호출해 출력이 느려지는 실수
- BrokenPipe를 처리하지 않아 `| head` 뒤에서 panic하는 실수
- 경로를 `String`으로 받아 비 UTF-8 파일 이름에서 실패하는 실수
- 출력 파일을 직접 덮어써 실패 시 깨진 파일을 남기는 실수
- 파일 전체를 메모리에 읽어 큰 로그에서 멈추는 실수

## 5장. 비동기와 병렬 처리(tokio, rayon)

`logscan`이 파일 수백 개를 한 번에 받거나 여러 서버에서 로그를 내려받기 시작하면 순차 처리로는 느립니다. 이때 가장 먼저 정할 것은 rayon과 tokio 가운데 어느 쪽이 맞는지입니다.

### 판단 기준과 도입 비용

기준은 작업이 무엇을 기다리는지입니다. 로컬 파일에서 패턴을 찾고 집계하는 일은 CPU를 쓰는 CPU 바운드 작업이므로 rayon이 맞습니다. rayon은 코어 수만큼 스레드를 두고 작업 훔치기(work stealing)로 일을 나눕니다. 원격 서버 수십 곳에 요청을 보내고 응답을 기다리는 일은 I/O 바운드 작업이므로 tokio가 맞습니다. tokio는 적은 스레드 위에서 대기 중인 작업 여럿을 번갈아 실행합니다. 파일 몇 개를 순차로 읽는 정도라면 둘 다 필요 없습니다.

CLI에서 비동기 런타임은 공짜가 아닙니다. 의존성과 컴파일 시간이 늘고, `async` 함수를 부르는 함수도 `async`가 되어야 하므로 시그니처가 위로 번집니다. 그래서 tokio는 정말 필요할 때만 넣고, 기능 플래그도 쓰는 것만 켭니다. 요청 수가 많지 않으면 `#[tokio::main(flavor = "current_thread")]`로 단일 스레드 런타임을 써도 충분합니다.

```toml
[dependencies]
rayon = "1"     # 버전 확인 필요
tokio = { version = "1", features = ["rt-multi-thread", "macros", "sync", "signal"] }  # 버전 확인 필요
futures = "0.3" # 버전 확인 필요
```

### rayon으로 여러 파일 처리

`par_iter`는 기존 반복자 코드를 거의 그대로 병렬로 바꿉니다. 파일마다 통계를 따로 만들고 마지막에 합치면 `Mutex`로 공유 상태를 잠글 일이 없습니다. 오류는 파일별 `Result`로 모아 `collect::<Result<Vec<_>, _>>()`로 처리하고, 출력은 결과를 다 모은 뒤 입력 순서대로 합니다. 스레드마다 바로 stdout에 쓰면 줄 순서가 실행마다 달라집니다.

```rust
use rayon::prelude::*;

let stats: Vec<FileStats> = paths
    .par_iter()
    .map(|p| scan_file(p).with_context(|| format!("{} 처리 실패", p.display())))
    .collect::<anyhow::Result<Vec<_>>>()?;

let total = stats.iter().fold(FileStats::default(), |acc, s| acc.merge(s));
```

`collect`는 병렬로 실행해도 입력 순서를 지키므로 `stats`를 그대로 출력하면 됩니다. 파일별 결과가 필요 없고 합계만 내면 된다면 `map` 다음에 `reduce`를 이어 병렬로 바로 합칠 수도 있습니다. 일부 파일이 실패해도 나머지를 보고하려면 `Vec<Result<_, _>>`로 모은 뒤 성공과 실패를 나눕니다.

### tokio로 원격 로그 가져오기

`#[tokio::main]`을 붙이면 `main`이 `async`가 되고 매크로가 런타임을 만들어 줍니다. 핵심은 동시성 제한입니다. 요청 수천 개를 한꺼번에 띄우면 원격 서버에 부담을 주고 파일 디스크립터가 바닥납니다. 스트림이라면 `buffer_unordered`, `tokio::spawn`으로 띄운 개별 태스크라면 `tokio::sync::Semaphore`에서 허가를 받은 뒤 요청하게 해 상한을 둡니다.

아래 예제는 2장의 `Command`에 URL 목록과 `--jobs` 옵션을 받는 `Fetch { urls: Vec<String>, jobs: usize }` 서브커맨드를 추가했다고 가정합니다.

```rust
use clap::Parser;
use futures::stream::{self, StreamExt};

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    let cli = Cli::parse();
    if let Command::Fetch { urls, jobs } = cli.command {
        let results: Vec<_> = stream::iter(urls)
            .map(|url| fetch_log(url))
            .buffer_unordered(jobs)
            .collect()
            .await;
        report(results)?;
    }
    Ok(())
}
```

받아 온 로그를 파싱하는 무거운 작업이나 동기 파일 I/O는 `spawn_blocking`으로 분리합니다. `async` 안에서 블로킹 호출을 하면 런타임 스레드가 멈춰 다른 요청까지 늦어집니다.

### Ctrl-C와 취소

tokio에서는 `tokio::signal::ctrl_c()`와 작업 future를 `select!`로 경쟁시킵니다. 신호가 먼저 오면 남은 작업 future가 drop되어 취소되고, 정리 코드로 넘어갑니다.

```rust
tokio::select! {
    res = run(args) => res,
    _ = tokio::signal::ctrl_c() => {
        cleanup_temp_files();
        anyhow::bail!("사용자가 중단했습니다");
    }
}
```

동기 코드에서는 ctrlc 크레이트로 핸들러를 등록해 `AtomicBool`을 세우고, rayon 작업 안에서 파일마다 플래그를 확인해 일찍 멈춥니다. 중단할 때는 4장의 원자적 쓰기에 쓰던 임시 파일을 지우고, 시그널로 중단되었음을 알리는 관례적 종료 코드로 끝냅니다. 정확한 값은 대상 플랫폼 관례를 확인해서 정합니다(확인 필요).

여러 작업을 돌리면서 진행 상황을 보여 주는 방법은 8장에서 indicatif와 함께 다루고, 병렬화의 실제 효과는 11장에서 측정합니다.

### 흔한 실수

- `async` 함수 안에서 `std::fs`나 무거운 계산을 그대로 호출해 런타임을 막음
- rayon 작업 안에서 tokio 런타임을 새로 만들거나 `block_on`을 중첩함
- 동시 요청 수를 제한하지 않아 원격 서버와 파일 디스크립터를 고갈시킴
- 스레드마다 stdout에 바로 써서 출력 순서가 섞임
- 네트워크 대기가 대부분인 작업에 rayon을 써서 스레드만 묶어 둠

## 6장. 로깅과 진단

`logscan`이 여러 파일을 병렬로 처리하기 시작하면 "지금 무엇을 하고 있는지"를 보여 줄 수단이 필요합니다. 출발점은 출력을 두 갈래로 나누는 것입니다. 사용자가 받으려는 결과는 stdout에, 진단 로그는 stderr에 씁니다. `logscan search timeout app.log | wc -l`처럼 결과를 파이프로 넘길 때 로그가 stdout에 섞이면 뒤쪽 명령이 로그 줄까지 데이터로 읽습니다. stderr로 보낸 로그는 터미널에만 보이고 파이프와 리다이렉트를 깨지 않습니다.

### tracing과 tracing-subscriber

tracing은 계측 API입니다. 코드에서 `info!`, `debug!` 같은 매크로로 이벤트를 남기고, 실제 출력 형식과 필터는 tracing-subscriber가 맡습니다. 라이브러리 계층은 tracing 매크로만 쓰고, 구독자 초기화는 `main.rs`에서 한 번만 합니다.

```toml
[dependencies]
tracing = "0.1"  # 버전 확인 필요
tracing-subscriber = { version = "0.3", features = ["env-filter"] }  # 버전 확인 필요
```

`-v`는 2장의 clap derive로 `ArgAction::Count`를 지정해 반복 횟수를 받고, `-q`는 불리언으로 받습니다. 기본 레벨은 warn으로 조용하게 둡니다. 평소에는 stderr가 깨끗하고, 문제가 생겼을 때만 `-v`, `-vv`로 자세히 봅니다. RUST_LOG가 설정되어 있으면 그 값을 우선합니다.

```rust
use tracing_subscriber::EnvFilter;

fn init_logging(verbose: u8, quiet: bool) {
    let level = match (quiet, verbose) {
        (true, _) => "error",
        (false, 0) => "warn",
        (false, 1) => "info",
        (false, 2) => "debug",
        _ => "trace",
    };
    let filter = EnvFilter::try_from_default_env()
        .unwrap_or_else(|_| EnvFilter::new(level));
    tracing_subscriber::fmt()
        .with_env_filter(filter)
        .with_writer(std::io::stderr)
        .init();
}
```

이 우선순위 규칙은 `--help`와 README에 적어 둡니다. 사용자가 `RUST_LOG`와 `-v`를 함께 줬을 때 어느 쪽이 이기는지 모르면 혼란스럽기 때문입니다.

### span으로 작업 단위 추적

병렬 처리 중에는 여러 파일의 로그가 뒤섞입니다. span을 쓰면 그 안에서 남긴 모든 이벤트에 파일 경로 같은 필드가 자동으로 붙습니다.

```rust
#[tracing::instrument(skip(pattern), fields(path = %path.display()))]
fn scan_file(path: &std::path::Path, pattern: &regex::Regex) -> anyhow::Result<usize> {
    let n = 0; // 실제 매칭 로직
    tracing::info!(matches = n, "scan finished");
    Ok(n)
}
```

값은 `info!(path = %p, matches = n)`처럼 구조화된 필드로 남기고, 메시지 문자열에 `format!`으로 이어 붙이지 않습니다. 필드로 남겨야 나중에 JSON 형식 출력으로 바꾸거나 필터링하기 쉽습니다.

### 버그 리포트용 진단 정보

사용자가 버그를 보고할 때 필요한 정보를 도구가 직접 내주면 지원에 드는 왕복이 줄어듭니다. `--version`의 상세판(clap의 `long_version`)에 커밋 해시, 빌드 대상, 활성 기능을 넣습니다. 이 값들은 `build.rs`에서 `cargo:rustc-env`로 환경 변수를 만들고 `env!`로 읽어 빌드 시점에 박아 둡니다. 여기에 OS, 읽은 설정 파일 경로, 관련 환경 변수를 출력하는 `logscan debug-info` 같은 서브커맨드를 더하면 이슈 템플릿에 그대로 붙여 넣게 할 수 있습니다. 토큰이나 비밀번호가 담긴 환경 변수는 덤프에서 반드시 빼야 합니다. 비밀 값 처리 원칙은 12장에서 다룹니다.

panic이 나면 `RUST_BACKTRACE=1`로 다시 실행해 백트레이스를 얻도록 안내합니다. panic 훅에서 "버그입니다. RUST_BACKTRACE=1로 재실행한 출력을 이슈에 첨부해 주세요" 같은 메시지를 stderr에 남기면 사용자가 무엇을 해야 할지 압니다. 진행 표시줄이 같은 stderr를 쓸 때 생기는 충돌은 8장에서 다룹니다.

### 흔한 실수

- 로그를 stdout에 출력해 파이프 결과를 오염시킴
- `println!`으로 남긴 디버그 출력을 지우지 않고 릴리스함
- 구독자 초기화를 잊어 모든 로그가 사라짐
- RUST_LOG와 `-v` 중 무엇이 우선하는지 문서화하지 않음
- 환경 덤프에 API 토큰 같은 비밀 값이 그대로 노출됨

## 7장. 테스트(단위, 통합, 스냅샷)

`logscan`의 테스트는 세 겹으로 나눕니다. 라이브러리 함수를 확인하는 단위 테스트, 빌드한 바이너리를 실제로 실행하는 통합 테스트, 출력 전체를 고정해 비교하는 스냅샷 테스트입니다. 겹마다 잡는 문제가 다르므로 하나로 다른 겹을 대신하지 않습니다.

### 단위 테스트

1장에서 로직을 `lib.rs`로 옮긴 덕분에 패턴 매칭과 통계 계산은 프로세스를 띄우지 않고 검증합니다. 핵심은 입력을 파일 경로가 아니라 `&str`이나 `impl BufRead`로 받는 순수 함수로 만드는 것입니다. 그러면 테스트에서 문자열을 넘기기만 하면 되고, 파일을 만들 필요가 없습니다. 아래 예제는 1장의 `count_matches`를 시그니처 그대로 테스트합니다. 테스트는 같은 파일 아래 `#[cfg(test)] mod tests`에 두는 것이 관례이며, 이 모듈은 비공개 함수도 볼 수 있습니다.

```rust
// src/lib.rs
pub fn count_matches(text: &str, pattern: &str) -> usize {
    text.lines().filter(|l| l.contains(pattern)).count()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn counts_only_matching_lines() {
        let text = "INFO ok\nERROR a\nERROR b\n";
        assert_eq!(count_matches(text, "ERROR"), 2);
    }
}
```

### 통합 테스트

`tests/` 디렉터리의 각 파일은 별도 크레이트로 컴파일되어 공개 API와 바이너리만 봅니다. 여러 파일이 공유할 도우미는 `tests/common/mod.rs`에 두고, 이 경로는 cargo가 독립 테스트로 실행하지 않습니다.

인자 해석, 종료 코드, 출력 내용처럼 사용자가 실제로 보는 동작은 assert_cmd로 바이너리를 실행해 확인합니다. 검사 조건은 predicates 크레이트의 `contains`, `is_empty`, `is_match`(정규식) 등을 조합해 씁니다. 테스트가 쓰는 파일은 tempfile의 `TempDir`이나 `NamedTempFile`로 만듭니다. 테스트는 기본으로 병렬 실행되므로 고정 경로나 공유 디렉터리를 쓰면 서로 파일을 덮어씁니다. 임시 디렉터리는 값이 드롭될 때 자동으로 지워집니다.

```toml
[dev-dependencies]
assert_cmd = "2"   # 버전 확인 필요
predicates = "3"   # 버전 확인 필요
tempfile = "3"     # 버전 확인 필요
insta = { version = "1", features = ["filters", "json"] }  # 버전 확인 필요
```

```rust
// tests/cli.rs
use assert_cmd::Command;
use predicates::prelude::*;
use std::fs;
use tempfile::TempDir;

#[test]
fn searches_errors_in_file() {
    let dir = TempDir::new().unwrap();
    let log = dir.path().join("app.log");
    fs::write(&log, "INFO start\nERROR disk full\n").unwrap();

    Command::cargo_bin("logscan").unwrap()
        .env_clear()
        .env("NO_COLOR", "1")
        .args(["search", "ERROR"])
        .arg(&log)
        .assert()
        .success()
        .stdout(predicate::str::contains("ERROR disk full"))
        .stderr(predicate::str::is_empty());
}

#[test]
fn reads_stdin_with_dash() {
    Command::cargo_bin("logscan").unwrap()
        .args(["search", "ERROR", "-"])
        .write_stdin("ERROR a\nERROR b\n")
        .assert()
        .success();
}

#[test]
fn missing_file_fails() {
    Command::cargo_bin("logscan").unwrap()
        .args(["search", "ERROR", "no-such.log"])
        .assert()
        .failure()
        .stderr(predicate::str::contains("logscan: error"));
}
```

`write_stdin`은 4장의 `-` 관례가 실제로 stdin을 읽는지 확인하는 가장 간단한 방법입니다. 3장에서 정한 종료 코드는 `.code(n)`으로 값까지 확인합니다. stdout만 검사하면 실패해도 통과하는 테스트가 생깁니다.

### 스냅샷 테스트

통계 표, `--json` 출력, 오류 메시지처럼 길거나 형식이 자주 바뀌는 출력은 insta로 고정합니다. `assert_snapshot!`이나 `assert_json_snapshot!`을 처음 실행하면 테스트 파일 옆 `snapshots/` 디렉터리에 새 스냅샷이 생기고, 이후 실행은 그 파일과 비교합니다. 차이가 나면 `cargo insta review`로 변경분을 하나씩 보고 승인하거나 거절합니다. 스냅샷 파일도 코드와 함께 커밋합니다. `cargo insta accept`로 한꺼번에 승인하면 회귀를 정답으로 굳힐 위험이 있습니다.

### 환경 의존 제거

테스트를 불안정하게 만드는 주범은 색상, 현재 시각, 절대 경로, 로캘입니다. 색상은 `NO_COLOR`나 `--color=never`를 넘겨 끕니다(구현은 8장). 시간은 함수가 시계를 인자로 받게 해 고정 값을 주입합니다. 임시 디렉터리 경로는 insta의 `filters` 설정으로 `[TEMP]` 같은 문자열로 치환합니다. 테스트 프로세스의 환경 변수는 `env_clear`와 `env`로 명시해, 개발자의 `RUST_LOG` 설정이 stderr 검증을 깨뜨리지 않게 합니다. 이 테스트를 여러 OS에서 돌리는 CI 구성은 13장에서 다룹니다.

### 흔한 실수

- `main.rs`에 로직을 몰아 단위 테스트를 쓸 수 없게 만듦
- 테스트끼리 같은 파일 경로를 공유해 병렬 실행 시 간헐적으로 실패함
- 스냅샷 변경을 확인 없이 일괄 accept함
- 색상 코드나 절대 경로가 스냅샷에 섞임
- 종료 코드는 보지 않고 stdout만 검사함

## 8장. 터미널 UI와 색상, 진행 표시

6장에서 로그를 stderr로 보냈다면 이제 남은 질문은 출력을 받는 쪽이 사람인지 프로그램인지입니다. `logscan`은 터미널에서는 매치를 색으로 강조하고 진행 상황을 보여 주되, 파이프나 CI에서는 깨끗한 텍스트만 내보내야 합니다.

### TTY 감지와 색상 결정

표준 라이브러리의 `std::io::IsTerminal`로 스트림이 터미널인지 검사합니다. stdout과 stderr는 따로 판단해야 합니다. `logscan app.log | less`처럼 stdout만 파이프로 가고 stderr는 여전히 터미널인 경우가 흔하기 때문입니다.

색상 사용 여부는 다음 우선순위로 정합니다. `--color=always`나 `--color=never`를 명시하면 그대로 따르고, 그렇지 않으면 `NO_COLOR` 환경 변수를 봅니다. `NO_COLOR`는 값이 비어 있지 않으면 색상을 끄라는 관례입니다. 둘 다 없으면 auto로 보고 TTY 여부로 결정합니다. `--color` 옵션은 2장의 derive API에 `ValueEnum`을 붙여 정의합니다.

```rust
use std::io::IsTerminal;
use clap::ValueEnum;

#[derive(Clone, Copy, ValueEnum)]
enum ColorWhen { Auto, Always, Never }

fn use_color(when: ColorWhen, is_tty: bool) -> bool {
    match when {
        ColorWhen::Always => true,
        ColorWhen::Never => false,
        ColorWhen::Auto => {
            let no_color = std::env::var_os("NO_COLOR")
                .is_some_and(|v| !v.is_empty());
            !no_color && is_tty
        }
    }
}

// 호출: use_color(args.color, std::io::stdout().is_terminal())
```

### 색상 크레이트

anstream은 출력 스트림이 터미널이 아니면 ANSI 코드를 자동으로 걷어 내는 스트림을 제공하고, Windows 터미널의 ANSI 지원 차이도 흡수합니다. owo-colors는 `"ERROR".red().bold()`처럼 스타일을 붙이는 쪽에 집중합니다. 둘은 역할이 다르므로 함께 써도 되지만, 색상 결정 경로는 하나로 정해 일관되게 씁니다. 출력 지점마다 따로 판단하면 어떤 줄은 색이 남고 어떤 줄은 빠지는 결과가 나옵니다.

### indicatif 진행 표시줄

여러 파일을 스캔할 때 indicatif `ProgressBar`로 진행률을 보여 줍니다. 진행 표시줄은 반드시 stderr에 그립니다. stdout에 그리면 결과 데이터에 제어 문자가 섞여 다음 명령이 깨집니다. 5장의 병렬 처리 구조에서는 작업 하나가 끝날 때마다 `inc(1)`만 호출하면 됩니다.

```toml
[dependencies]
indicatif = "0"   # 버전 확인 필요
owo-colors = "4"  # 버전 확인 필요
```

```rust
use indicatif::{ProgressBar, ProgressDrawTarget};

let pb = ProgressBar::new(files.len() as u64);
if !std::io::stderr().is_terminal() {
    pb.set_draw_target(ProgressDrawTarget::hidden());
}
// 진행 중 메시지는 println! 대신 pb.println으로
pb.println(format!("건너뜀: {}", path.display()));
```

진행 표시 중에 `println!`이나 `eprintln!`을 직접 쓰면 표시줄과 줄이 엉킵니다. `pb.println`이나 `pb.suspend`로 표시줄을 잠시 걷어 내고 출력합니다.

### 대화형 입력과 TUI

dialoguer로 "삭제할까요?" 같은 확인이나 선택을 받을 수 있습니다. stdin이 TTY가 아니거나 CI에서 실행 중이면 프롬프트를 띄우지 않습니다. `--yes` 플래그나 기본값으로 진행하고, 그럴 수 없으면 무엇을 지정해야 하는지 알려 주는 오류로 끝냅니다. 그렇지 않으면 스크립트가 입력을 기다리며 영원히 멈춥니다.

ratatui 같은 전체 화면 TUI는 실시간 대시보드처럼 지속적인 상호작용이 본질인 도구에만 맞습니다. `logscan` 같은 일반 CLI는 줄 단위 출력이 파이프와 스크립트에 훨씬 잘 어울립니다. 테스트에서 색상을 끄는 방법은 7장에서 다뤘습니다.

### 흔한 실수

- 파일이나 파이프로 나가는 출력에 색상 코드를 그대로 남김
- 진행 표시줄을 stdout에 그려 결과 데이터를 오염시킴
- `NO_COLOR`를 무시함
- 비 TTY 환경에서 프롬프트를 띄워 스크립트가 멈춤
- 진행 표시 중 `println!`으로 화면이 깨짐

## 9장. 외부 프로세스 호출과 서명된 업데이트

`logscan`은 압축된 로그를 풀려고 `zcat`을 부르거나 저장소 정보를 얻으려고 `git`을 부릅니다. 스스로를 새 버전으로 바꾸는 자체 업데이트도 바깥과 맞닿는 지점입니다. 두 경우 모두 신뢰할 수 없는 입력이 실행으로 이어지지 않게 막는 것이 핵심입니다.

### 셸을 거치지 않고 명령 실행하기

`std::process::Command`는 인자를 하나씩 운영체제에 넘깁니다. `sh -c`에 문자열을 이어 붙여 넘기면 `access.log; rm -rf ~` 같은 파일명이 명령으로 해석됩니다. 인자를 `arg`와 `args`로 따로 넘기면 사용자 입력은 언제나 값으로만 다뤄집니다. 파일명이 `-`로 시작해 옵션으로 오인되는 일도 있으므로, 명령이 지원하면 `--`를 앞에 둡니다.

```rust
use std::process::Command;
use anyhow::{bail, Context, Result};

fn read_gz(path: &std::path::Path) -> Result<String> {
    let zcat = which::which("zcat")
        .context("zcat을 찾을 수 없습니다. gzip 패키지를 설치하세요")?;
    let out = Command::new(zcat)
        .arg("--")
        .arg(path)
        .output()
        .with_context(|| format!("zcat 실행 실패: {}", path.display()))?;
    if !out.status.success() {
        let code = out.status.code().map_or("시그널".into(), |c| c.to_string());
        bail!("zcat 종료({code}): {}", String::from_utf8_lossy(&out.stderr));
    }
    Ok(String::from_utf8_lossy(&out.stdout).into_owned())
}
```

`output()`은 stdout과 stderr를 모두 캡처하고, `status()`는 출력을 상속한 채 종료 상태만 돌려줍니다. 시그널로 끝난 프로세스는 `status.code()`가 `None`이므로 이 경우를 따로 처리합니다. 외부 명령의 출력은 UTF-8이라는 보장이 없어 `String::from_utf8_lossy`로 변환합니다. 데이터를 넘겨야 하면 `stdin(Stdio::piped())`로 자식을 띄우고 핸들에 씁니다. 실패 메시지에는 context로 어떤 명령이 왜 실패했는지 남기며, 이 메시지를 종료 코드로 바꾸는 방식은 3장을 따릅니다.

PATH 탐색은 which 크레이트에 맡깁니다. 명령이 없을 때 "No such file" 대신 설치 안내를 보여 줄 수 있고, Windows의 `.exe` 같은 확장자 차이도 흡수합니다.

외부 명령은 네트워크 마운트나 원격 저장소를 기다리다 멈출 수 있습니다. 그런데 표준 라이브러리의 `Child`에는 제한 시간을 두고 기다리는 메서드가 없습니다. `try_wait`로 주기적으로 확인하다가 시한이 지나면 `kill` 후 `wait`로 회수하거나, wait-timeout 같은 크레이트를 씁니다. `wait`를 빠뜨리면 종료된 자식이 좀비 프로세스로 남습니다.

### 신뢰 문제로서의 자체 업데이트

자체 업데이트는 신뢰할 수 없는 네트워크에서 받은 실행 파일로 실행 중인 자신을 바꾸는 일입니다. 그래서 단계마다 이유가 있습니다.

1. 현재 버전과 릴리스 메타데이터(예: GitHub Releases API)를 비교합니다.
2. 자기 플랫폼용 산출물을 고르고 내려받습니다.
3. 체크섬을 확인해 전송 중 손상을 걸러 냅니다.
4. 서명을 검증합니다. 체크섬 파일도 같은 경로로 받으므로 공격자는 둘을 함께 바꿀 수 있습니다. 바이너리에 내장한 minisign 또는 ed25519 공개키로 검증해야 출처를 믿을 수 있습니다.
5. 같은 디렉터리의 임시 파일에 쓰고 실행 권한을 준 뒤 rename으로 교체합니다.

```rust
fn verify_and_install(bin: &[u8], sig: &[u8], target: &Path) -> Result<()> {
    let key = PublicKey::from_bytes(EMBEDDED_PUBKEY)?;
    key.verify(bin, sig).context("서명 검증 실패: 설치를 중단합니다")?;
    atomic_replace(bin, target) // 임시 파일 작성, 권한 설정, rename
}
```

검증에 실패하면 아무것도 바꾸지 않고 중단합니다. rename의 원리는 4장의 원자적 쓰기와 같습니다. Windows는 실행 중인 파일을 덮어쓸 수 없어 기존 파일 이름을 먼저 바꿔 두는 방식이 필요하며, self-replace나 self_update 같은 크레이트가 이 차이를 다룹니다. 다운로드를 비동기로 처리하려면 5장의 tokio 구성을 그대로 씁니다.

업데이트 확인은 2장의 방식으로 `logscan self-update` 같은 서브커맨드를 따로 두어 사용자가 원할 때만 네트워크에 접근하게 합니다. Homebrew, 배포판 패키지, cargo install로 설치한 경우에는 자체 업데이트를 끕니다. 그대로 두면 패키지 관리자의 기록과 실제 파일이 어긋납니다. 설치 경로로 판별하거나 빌드 시 기능 플래그로 끄고, 해당 관리자의 업데이트 명령을 안내합니다. 체크섬과 서명 파일을 릴리스 산출물로 만드는 일은 10장, 공급망 보안 전반은 12장에서 다룹니다.

### 흔한 실수

- `sh -c`에 사용자 입력을 이어 붙여 명령 주입을 허용함
- `output()` 뒤 `status.success()`를 확인하지 않아 실패를 놓침
- 체크섬만 검증하고 서명은 검증하지 않음
- 실행 파일을 제자리에서 덮어써 중단 시 깨진 바이너리를 남김
- 패키지 관리자로 설치한 사본을 자체 업데이트로 바꿈

## 10장. 빌드와 크로스 컴파일과 배포

9장의 자체 업데이트는 서명된 산출물이 이미 있다고 가정했습니다. 이 장은 그 산출물을 플랫폼마다 만들고 사용자에게 전달하는 경로를 다룹니다.

### release 프로필과 타깃 트리플

배포용 바이너리는 `cargo build --release`로 만듭니다. release 프로필은 debug 프로필과 달리 최적화를 켜고 디버그 단언(`debug_assert!`)과 정수 오버플로 검사를 끕니다. 결과물은 `target/release/logscan`에 생깁니다. `lto`, `strip` 같은 세부 옵션과 그 대가는 11장에서 다룹니다.

빌드 대상은 타깃 트리플로 지정합니다. 형식은 아키텍처-벤더-OS-환경이며 `x86_64-unknown-linux-gnu`, `x86_64-unknown-linux-musl`, `aarch64-apple-darwin`, `x86_64-pc-windows-msvc`가 대표 예입니다. `rustup target add`는 해당 타깃의 표준 라이브러리만 내려받습니다. 링커와 C 툴체인은 따로 갖춰야 하므로 명령 하나로 크로스 컴파일이 끝나지 않습니다.

### cross와 musl 정적 링크

크로스 컴파일은 대개 링커와 C 의존성에서 막힙니다. cross 도구는 타깃별 툴체인을 담은 컨테이너 안에서 빌드해 이 문제를 피합니다.

```bash
rustup target add x86_64-unknown-linux-musl
cross build --release --target aarch64-unknown-linux-musl
```

리눅스 배포에는 musl 타깃이 편합니다. 정적 링크한 바이너리는 glibc 버전에 의존하지 않아 오래된 배포판에서도 실행됩니다. 다만 openssl처럼 C 라이브러리에 기대는 크레이트가 있으면 빌드가 까다로워지므로 rustls 같은 순수 Rust 대안을 고릅니다. musl 기본 할당자는 glibc와 성능 특성이 다르므로 11장의 방법으로 직접 측정합니다.

### macOS와 Windows

macOS와 Windows는 해당 OS 러너에서 빌드하는 편이 현실적입니다. macOS는 Intel과 Apple Silicon 타깃을 각각 빌드하고, 필요하면 `lipo`로 universal 바이너리를 만듭니다. Windows는 보통 msvc 환경을 쓰며 산출물 이름에 `.exe`가 붙습니다. CI 매트릭스로 묶으면 다음과 같습니다.

```yaml
strategy:
  matrix:
    include:
      - { os: ubuntu-latest,  target: x86_64-unknown-linux-musl }
      - { os: macos-latest,   target: aarch64-apple-darwin }
      - { os: windows-latest, target: x86_64-pc-windows-msvc }
steps:
  - run: rustup target add ${{ matrix.target }}
  - run: cargo build --release --target ${{ matrix.target }}
```

### 배포 채널

- `cargo install`: Rust 툴체인이 있는 사용자가 소스에서 빌드합니다. 가장 간단하지만 설치 시간이 깁니다.
- GitHub Releases: 타깃별 아카이브와 체크섬 파일을 올립니다. 9장의 자체 업데이트도 이 산출물을 읽습니다.
- Homebrew: tap 저장소에 formula를 두고 릴리스 아카이브를 가리킵니다.
- cargo-binstall: 미리 빌드한 바이너리를 찾아 설치하므로 컴파일을 건너뜁니다.
- 배포판 패키지: deb, rpm 등은 cargo-deb 같은 전용 도구로 만듭니다.

### 자동 완성, man 페이지, cargo-dist

2장에서 clap derive로 정의한 `Cli`가 그대로 입력이 됩니다. clap_complete는 bash, zsh, fish, PowerShell 자동 완성 스크립트를, clap_mangen은 man 페이지를 생성합니다. `build.rs`에서 만들 수도 있지만, 숨김 서브커맨드나 xtask로 생성하면 빌드 스크립트가 가벼워집니다.

```rust
use clap::CommandFactory;
use clap_complete::{generate, Shell};

fn write_assets(shell: Shell) -> std::io::Result<()> {
    let mut cmd = Cli::command();
    generate(shell, &mut cmd, "logscan", &mut std::io::stdout());
    let man = clap_mangen::Man::new(Cli::command());
    man.render(&mut std::fs::File::create("logscan.1")?)
}
```

생성한 파일은 라이선스 파일과 함께 아카이브에 넣습니다. 빌드 매트릭스, 아카이브 작성, 설치 스크립트, 릴리스 업로드까지 손으로 엮기 번거롭다면 cargo-dist 같은 도구가 이 과정을 자동화합니다. 버전 정책과 릴리스 자동화는 13장에서 이어 갑니다.

### 흔한 실수

- 최신 배포판에서 glibc 타깃으로 빌드한 바이너리를 오래된 서버에 배포합니다.
- C 의존성을 놓친 채 `rustup target add`만으로 크로스 컴파일을 시도합니다.
- 아카이브에 자동 완성 스크립트, man 페이지, 라이선스 파일을 빠뜨립니다.
- 체크섬 없이 바이너리만 올립니다.
- Windows의 `.exe` 확장자와 경로 구분자 차이를 스크립트에서 무시합니다.

## 11장. 성능 측정과 최적화

10장에서 release 빌드를 만들었으니, 이제 그 바이너리가 실제로 얼마나 빠른지 잽니다. 원칙은 하나입니다. 추측으로 고치지 않고, 바꾸기 전후를 같은 조건에서 비교합니다. 같은 입력 파일, 같은 빌드 프로필, 다른 무거운 작업이 돌지 않는 기계에서 재야 차이를 믿을 수 있습니다.

### 두 층의 측정

CLI 전체 실행 시간은 hyperfine으로 잽니다. 워밍업 실행으로 파일 캐시를 데운 뒤 여러 번 실행해 평균과 편차를 보여 주고, 명령 두 개를 나란히 비교합니다.

```bash
cargo build --release
hyperfine --warmup 3 \
  'logscan-old search ERROR big.log' \
  './target/release/logscan search ERROR big.log'
```

함수 단위 성능은 criterion으로 잽니다. `benches/` 디렉터리에 파일을 두고 `Cargo.toml`에 `[[bench]]`와 `harness = false`를 적습니다. 1장에서 로직을 `lib.rs`로 분리해 두었기 때문에 줄 파싱 함수를 바로 벤치마크할 수 있습니다.

```toml
[dev-dependencies]
criterion = "0"  # 버전 확인 필요

[[bench]]
name = "parse"
harness = false
```

```rust
use criterion::{black_box, criterion_group, criterion_main, Criterion};
use logscan::parse_line;

fn bench_parse(c: &mut Criterion) {
    let line = "2026-01-01T00:00:00Z ERROR db timeout";
    c.bench_function("parse_line", |b| b.iter(|| parse_line(black_box(line))));
}

criterion_group!(benches, bench_parse);
criterion_main!(benches);
```

`cargo bench`로 실행하면 criterion이 이전 실행 결과와 비교해 변화를 알려 줍니다. `black_box`는 컴파일러가 결과를 쓰지 않는 계산을 지워 버리지 못하게 막습니다. 5장의 병렬 처리도 같은 방법으로 효과를 확인합니다.

### 프로파일링

어디가 느린지는 perf와 cargo flamegraph로 찾습니다. flamegraph는 호출 스택별로 시간이 어디에 쓰였는지 그림으로 보여 주므로, 넓게 퍼진 막대부터 살펴봅니다.

```bash
cargo install flamegraph
cargo flamegraph --bin logscan -- search ERROR big.log
```

release 빌드는 기본으로 디버그 심볼이 적어 함수 이름이 흐려집니다. 프로파일링할 때는 release 프로필에 `debug = true`를 켜거나 이를 켠 별도 프로필을 둡니다.

### 흔한 병목

logscan 같은 로그 도구에서는 다음 병목이 자주 나옵니다.

- `lines()`는 줄마다 새 `String`을 할당합니다. 버퍼 하나를 `clear()`하며 `read_until`로 재사용합니다(4장의 스트리밍 패턴).
- 습관적인 `clone()`과 `to_string()`은 큰 로그에서 할당을 줄 수만큼 늘립니다. 결과를 저장할 필요가 없으면 `&str`로 빌려 씁니다.
- 반복문 안에서 `Regex::new`를 부르면 매 줄 정규식을 컴파일합니다. 시작할 때 한 번 만들거나 `std::sync::LazyLock`에 담아 재사용합니다.
- `println!`을 반복하면 호출마다 stdout을 잠급니다. `stdout().lock()`을 `BufWriter`로 감싸 씁니다. 버퍼링 원리는 4장에서 설명했습니다.

### 프로필 옵션과 바이너리 크기

```toml
[profile.release]
lto = true
codegen-units = 1
panic = "abort"
strip = true
# opt-level = "z"  # 크기 우선
```

`lto`와 `codegen-units = 1`은 크레이트 경계를 넘는 최적화를 허용하는 대신 빌드 시간을 늘립니다. `panic = "abort"`는 unwinding 코드를 빼서 바이너리를 줄이지만 panic을 잡아 정리하는 동작이 사라집니다. `strip`은 심볼을 지워 크기를 줄이고, `opt-level`을 `"s"`나 `"z"`로 두면 속도보다 크기를 우선합니다. 효과는 코드와 환경마다 다르므로 하나씩 켜며 측정합니다. 크기가 어디서 오는지는 cargo bloat 같은 도구로 확인하고, 쓰지 않는 의존성과 기능 플래그가 크기를 키운다는 점도 기억합니다.

### 시작 시간

CLI는 짧게 자주 실행되므로 시작 시간이 체감 성능을 좌우합니다. `hyperfine 'logscan --version'`으로 가장 가벼운 경로를 재 보고, 필요 없는 설정 로드나 런타임 초기화가 앞에 있다면 실제로 필요할 때까지 미룹니다.

### 흔한 실수

- 측정 없이 감으로 최적화함
- debug 빌드로 성능을 잼
- 반복문 안에서 `Regex::new` 호출
- 잠그지 않은 stdout에 `println!` 반복
- 효과 확인 없이 프로필 옵션을 전부 켬

의존성과 기능 플래그를 줄이는 일은 보안 관점에서 12장이 다시 다룹니다.

## 12장. 보안과 의존성 관리

CLI 도구의 보안은 두 축으로 나뉩니다. 코드 바깥에서 들어오는 의존성 공급망과, 코드 안에서 다루는 입력과 비밀 값입니다. 외부 명령 주입과 업데이트 서명 검증은 9장에서 다뤘으므로 여기서는 나머지를 봅니다.

### 의존성 줄이기와 고정하기

의존성이 늘면 공격 면이 넓어지고, 검토하고 갱신할 코드도 함께 늘어납니다. 크레이트 하나를 추가하면 그 크레이트의 전이 의존성도 따라 들어오기 때문입니다. 추가 전후로 `cargo tree`를 실행해 무엇이 늘었는지 확인하는 습관을 들입니다. 기본 기능이 쓰지 않는 의존성을 끌어오는 경우가 많으므로 필요한 기능만 켭니다.

```toml
[dependencies]
serde = { version = "1", default-features = false, features = ["derive", "std"] } # 버전 확인 필요
regex = { version = "1", default-features = false, features = ["std", "unicode-perl"] } # 버전 확인 필요
```

`logscan` 같은 바이너리 크레이트는 `Cargo.lock`을 저장소에 커밋합니다. 그래야 빌드를 재현할 수 있고 감사 대상 버전도 고정됩니다. 사용자가 `cargo install --locked`로 설치하면 이 잠금 파일을 그대로 따르고, 이 옵션이 없으면 설치 시점에 새로 해석한 버전이 들어옵니다.

### 감사 도구

- cargo audit: RustSec 권고 데이터베이스와 `Cargo.lock`을 대조해 알려진 취약 버전을 찾습니다.
- cargo deny: `deny.toml` 하나로 라이선스 허용 목록, 중복 버전, 허용 레지스트리와 git 출처, 권고 검사를 설정합니다.
- cargo vet: 의존성마다 누가 검토했는지 기록을 남기고, 다른 조직의 감사 기록을 가져와 신뢰 범위를 넓힙니다.

audit는 알려진 취약점을, deny는 정책 위반을, vet은 검토되지 않은 코드의 유입을 막습니다. 셋은 겹치지 않으므로 프로젝트 규모에 맞춰 audit부터 시작하고 필요할 때 나머지를 더합니다. 이 검사를 CI에 넣고 의존성 업데이트를 자동화하는 운영은 13장에서 다룹니다.

### 코드 안쪽: unsafe, 비밀 값, 경로

unsafe는 직접 쓰지 않는 것이 원칙입니다. 크레이트 루트에 `#![forbid(unsafe_code)]`를 두면 컴파일러가 이를 강제합니다. 꼭 필요하면 범위를 가장 좁게 잡고 안전 조건을 `// SAFETY:` 주석으로 남깁니다.

비밀 값은 `--token` 같은 인자로 받지 않습니다. 명령줄 인자는 프로세스 목록과 셸 기록에 그대로 남기 때문입니다. 환경 변수, 사용자만 읽을 수 있게 권한을 제한한 설정 파일, 표준 입력으로 받습니다. 로그와 오류 메시지에도 비밀 값이 새지 않도록 `Debug` 출력을 직접 구현해 가립니다.

```rust
pub struct Token(String);

impl std::fmt::Debug for Token {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("Token(***)")
    }
}
```

사용자가 준 경로는 `..`나 절대 경로로 기준 디렉터리를 벗어날 수 있습니다. `canonicalize`로 정규화한 뒤 기준 디렉터리를 접두사로 갖는지 확인합니다.

```rust
use std::path::{Path, PathBuf};

fn resolve_within(base: &Path, user: &Path) -> anyhow::Result<PathBuf> {
    let base = base.canonicalize()?;
    let full = base.join(user).canonicalize()?;
    anyhow::ensure!(full.starts_with(&base), "기준 디렉터리 밖 경로: {}", user.display());
    Ok(full)
}
```

디렉터리를 순회할 때는 심볼릭 링크를 따라갈지 명시적으로 정합니다. 따라가면 기준 디렉터리 밖을 읽거나 순환에 빠질 수 있습니다. 확인한 시점과 실제로 여는 시점 사이에 파일이 바뀌는 경쟁 조건(TOCTOU)도 있으므로, 확인 후 다시 경로로 여는 대신 연 파일 핸들을 그대로 씁니다.

### 퍼징

로그 파서처럼 신뢰할 수 없는 입력을 받는 함수는 퍼징 대상으로 좋습니다. cargo fuzz는 libFuzzer 기반이며 nightly 툴체인이 필요합니다.

```rust
#![no_main]
use libfuzzer_sys::fuzz_target;

fuzz_target!(|data: &[u8]| {
    if let Ok(s) = std::str::from_utf8(data) {
        let _ = logscan::parse_line(s);
    }
});
```

`cargo fuzz run parse_line`으로 실행하면 panic을 일으키는 입력을 찾아 저장합니다.

### 흔한 실수

- 기본 기능을 그대로 켜 두어 쓰지 않는 의존성까지 들여옴
- 비밀 값을 명령줄 인자로 받음
- audit 경고를 무시 목록에 넣고 사유와 기한 없이 방치함
- 디렉터리 순회에서 심볼릭 링크를 무조건 따라감

## 13장. 유지보수와 릴리스 운영

`logscan`을 한 번 릴리스하면 그때부터 사용자 스크립트와 파이프라인이 이 도구에 기댑니다. 그래서 유지보수는 무엇을 약속했는지 정하는 일에서 출발합니다.

### 무엇이 공개 API인가

CLI의 공개 API는 플래그와 옵션 이름, 서브커맨드 구조, 종료 코드의 의미, 출력 형식입니다. 다만 사람용 출력까지 고정하면 메시지 문구 하나 고치기도 어려워집니다. 그래서 문서에 "사람용 출력은 바뀔 수 있으니 자동화에는 `--json`을 쓰라"고 밝히고, 안정성은 `--json`에만 약속하는 방식을 권합니다. `--json`에 필드를 추가하는 변경은 호환되지만 필드 제거, 이름 변경, 타입 변경은 호환을 깹니다. 형식을 크게 바꿀 가능성이 있으면 출력에 `"schema_version": 1` 같은 필드를 두어 소비자가 분기하게 합니다. 출력 형식 회귀는 7장의 스냅샷 테스트로 잡습니다.

시맨틱 버전은 이 공개 API를 기준으로 적용합니다. 플래그 제거나 종료 코드 의미 변경은 메이저, 새 플래그나 `--json` 필드 추가는 마이너, 동작을 바꾸지 않는 버그 수정은 패치입니다. 0.x 단계에서는 마이너 올림이 호환 파괴를 뜻하는 관례가 있으므로, 사용자가 스크립트를 짜기 시작했다면 1.0으로 올려 약속을 분명히 합니다.

### 폐기 절차와 MSRV

플래그를 없앨 때는 바로 지우지 않습니다. 새 이름을 만들고 옛 이름은 clap의 `alias`나 `hide`로 남긴 채 stderr에 경고를 냅니다. CHANGELOG에 제거 예정을 적고, 한 릴리스 이상 유예한 뒤 다음 메이저에서 제거합니다.

MSRV는 `Cargo.toml`의 `rust-version` 필드로 선언합니다. MSRV를 올리는 일을 마이너로 볼지 메이저로 볼지는 프로젝트마다 다르므로 정책을 정해 README에 적습니다. 선언만 하고 검증하지 않으면 의미가 없으니 CI에서 해당 툴체인으로 빌드합니다.

```toml
[package]
name = "logscan"
version = "1.2.0"
edition = "2021"
rust-version = "1.xx"  # 실제 MSRV로 교체, 버전 확인 필요
```

CHANGELOG는 Keep a Changelog 형식(Added, Changed, Deprecated, Removed, Fixed)으로 관리합니다. 커밋 메시지를 Conventional Commits로 쓰면 도구가 초안을 자동으로 만듭니다.

### 릴리스 자동화와 CI

release-plz는 main 브랜치 변경을 보고 버전 올림과 CHANGELOG 갱신 PR을 열고, 병합되면 태그와 게시까지 진행합니다. cargo-release는 로컬에서 명령 하나로 버전 올림, 태그, 게시를 실행합니다. 각 도구의 세부 옵션은 공식 문서에서 확인합니다. 산출물 빌드와 배포 채널은 10장에서 다룬 방식에 연결합니다.

CI는 사람의 기억 대신 약속을 지키는 장치입니다.

```yaml
jobs:
  check:
    strategy:
      matrix:
        os: [ubuntu-latest, macos-latest, windows-latest]
        toolchain: [stable, "1.xx"]  # MSRV, 확인 필요
    runs-on: ${{ matrix.os }}
    steps:
      - uses: actions/checkout@v4
      - uses: dtolnay/rust-toolchain@master
        with:
          toolchain: ${{ matrix.toolchain }}
          components: rustfmt, clippy
      - run: cargo fmt --check
      - run: cargo clippy --all-targets -- -D warnings
      - run: cargo test --locked
```

12장의 cargo audit, cargo deny도 같은 워크플로에 단계로 넣습니다.

### 의존성 업데이트와 이슈 대응

Dependabot이나 Renovate로 의존성 업데이트 PR을 받습니다. 작은 업데이트는 묶어서 PR 수를 줄이고, `Cargo.lock` 변경이 CI를 통과한 뒤에만 병합합니다. 버그 리포트 템플릿에는 6장에서 만든 `logscan --version` 상세 출력과 OS, 셸 정보를 필수 항목으로 넣어 재현 질문을 줄입니다.

### 흔한 실수

- 마이너 릴리스에서 `--json` 필드 이름을 바꿈
- 사람용 출력을 파싱하라고 안내함
- 예고 없이 플래그를 제거함
- `rust-version` 없이 최신 문법을 도입함
- `Cargo.lock`을 확인하지 않고 의존성 업데이트 PR을 자동 병합함

