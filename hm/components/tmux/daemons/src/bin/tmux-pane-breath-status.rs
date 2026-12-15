use std::{
    env, fs,
    os::unix::fs::MetadataExt,
    time::{SystemTime, UNIX_EPOCH},
};

const TICKS_PER_SECOND: u64 = 100;
const IGNORED: [&str; 11] = [
    "zsh", "bash", "fish", "sh", "nu", "tmux", "ps", "awk", "cat", "sed", "grep",
];

fn busy_since(stat: &str, tty: u32) -> Option<u64> {
    let (head, tail) = stat.rsplit_once(')')?;
    let fields: Vec<&str> = tail.split_whitespace().collect();
    if fields.get(4)?.parse::<i32>().ok()? as u32 != tty {
        return None;
    }
    let comm = head.split_once('(')?.1.split_whitespace().next()?;
    if IGNORED.contains(&comm) {
        return None;
    }
    Some(fields.get(19)?.parse::<u64>().ok()? / TICKS_PER_SECOND)
}

fn elapsed(tty_path: &str) -> Option<u64> {
    let tty = fs::metadata(tty_path).ok()?.rdev() as u32;
    let uptime = fs::read_to_string("/proc/uptime").ok()?;
    let uptime: u64 = uptime.split('.').next()?.parse().ok()?;

    fs::read_dir("/proc")
        .ok()?
        .flatten()
        .filter(|e| e.file_name().as_encoded_bytes()[0].is_ascii_digit())
        .filter_map(|e| fs::read(e.path().join("stat")).ok())
        .filter_map(|stat| busy_since(&String::from_utf8_lossy(&stat), tty))
        .map(|start| uptime.saturating_sub(start))
        .max()
}

fn color(elapsed: u64, current: bool, odd: bool) -> &'static str {
    let (even_color, odd_color) = match elapsed {
        0 if current => return "#a6e22e",
        0 => return "#2f3340",
        1..=59 => ("#e0af68", "#f6c177"),
        60..=299 => ("#ff9e64", "#e0af68"),
        _ => ("#f7768e", "#ff5c8a"),
    };
    if odd {
        odd_color
    } else {
        even_color
    }
}

fn main() {
    let tty = env::args().nth(1).unwrap_or_default();
    let current = env::args().nth(2).as_deref() == Some("current");
    let odd = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .is_ok_and(|now| now.as_secs() % 2 == 1);
    let color = color(elapsed(&tty).unwrap_or(0), current, odd);
    print!("#[fg={color}]●");
}

#[cfg(test)]
mod tests {
    use super::*;

    fn stat(comm: &str) -> String {
        format!("42 ({comm}) S 1 42 42 34817 42 0 0 0 0 0 0 0 0 0 20 0 1 0 12345 0 0")
    }

    #[test]
    fn reads_start_time_of_busy_processes_on_the_tty() {
        assert_eq!(busy_since(&stat("node"), 34817), Some(123));
        assert_eq!(busy_since(&stat("a) b (c"), 34817), Some(123));
        assert_eq!(busy_since(&stat("node"), 34818), None);
        assert_eq!(busy_since(&stat("zsh"), 34817), None);
    }

    #[test]
    fn colors_follow_elapsed_time() {
        assert_eq!(color(0, true, true), "#a6e22e");
        assert_eq!(color(0, false, true), "#2f3340");
        assert_eq!(color(59, true, false), "#e0af68");
        assert_eq!(color(60, true, false), "#ff9e64");
        assert_eq!(color(300, true, true), "#ff5c8a");
    }
}
