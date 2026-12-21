//! Non-destructive corner packing for known passive HUD panels.
use egui::{Pos2, Rect, Vec2, pos2};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum Corner { TopLeft, TopRight, BottomLeft, BottomRight }

pub(super) fn corner(id: &str) -> Option<Corner> {
    use Corner::*;
    Some(match id {
        "status" | "buffs" | "cast" | "pending" | "countdown" | "objective"
        | "timers_recasts" | "timers_buffs" | "timers_debuffs"
        | "mod:job-gauges:gauges" | "mod:equipment-grid:grid" => TopLeft,
        "minimap" | "widescan" | "skillchains" | "regime" => TopRight,
        "chat" | "where" | "mod:mobile-ui:mui_where" => BottomLeft,
        "mod:mobile-ui:mui_dock" => TopRight,
        "party" | "alliance1" | "alliance2" | "target" | "focus"
        | "mod:mobile-ui:mui_party" | "mod:mobile-ui:mui_alliance"
        | "mod:mobile-ui:mui_targets" | "mod:inventory-hud:bags" => BottomRight,
        _ => return None,
    })
}

pub(super) fn hint(c: Corner) -> (f32, f32) {
    match c {
        Corner::TopLeft => (0.008, 0.055),
        Corner::TopRight => (-0.008, 0.055),
        Corner::BottomLeft => (0.008, 0.70),
        Corner::BottomRight => (-0.008, 0.70),
    }
}

/// Prefer the requested corner, then the other corner on the same side, then the opposite side.
/// No managed box is placed over the central play area or another managed box when a fit exists.
/// On a saturated screen the caller keeps the window reachable rather than hiding it.
pub(super) fn place(screen: Rect, size: Vec2, preferred: Corner, occupied: &[Rect]) -> Option<Pos2> {
    use Corner::*;
    if !size.x.is_finite() || !size.y.is_finite() || size.x <= 0.0 || size.y <= 0.0 {
        return None;
    }
    let order = match preferred {
        TopLeft => [TopLeft, BottomLeft, TopRight, BottomRight],
        TopRight => [TopRight, BottomRight, TopLeft, BottomLeft],
        BottomLeft => [BottomLeft, TopLeft, BottomRight, TopRight],
        BottomRight => [BottomRight, TopRight, BottomLeft, TopLeft],
    };
    let gap = 6.0;
    for c in order {
        let left = matches!(c, TopLeft | BottomLeft);
        let top = matches!(c, TopLeft | TopRight);
        let x = if left { screen.min.x + gap } else { screen.max.x - gap - size.x };
        let mut y = if top { screen.min.y + 32.0 } else { screen.max.y - gap - size.y };
        let side = screen.width() * 0.37;
        if size.x + gap > side || size.y + gap > screen.height() - 38.0 { continue; }
        for _ in 0..=occupied.len() {
            let r = Rect::from_min_size(pos2(x, y), size);
            if r.min.y < screen.min.y + 32.0 || r.max.y > screen.max.y - gap { break; }
            let collisions: Vec<_> = occupied.iter().filter(|o| o.expand(gap).intersects(r)).collect();
            if collisions.is_empty() { return Some(r.min); }
            y = if top {
                collisions.iter().map(|o| o.max.y + gap + 0.5).fold(y, f32::max)
            } else {
                collisions.iter().map(|o| o.min.y - gap - 0.5 - size.y).fold(y, f32::min)
            };
        }
    }
    None
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn known_hud_only() {
        assert_eq!(corner("mod:job-gauges:gauges"), Some(Corner::TopLeft));
        assert_eq!(corner("window"), None);
        assert_eq!(corner("mod:other:dialog"), None);
    }
    #[test]
    fn four_corners_stack_without_overlap() {
        let screen = Rect::from_min_size(pos2(0.0, 0.0), egui::vec2(1000.0, 500.0));
        let mut occupied = Vec::new();
        for c in [Corner::TopLeft, Corner::TopLeft, Corner::TopRight, Corner::BottomLeft, Corner::BottomRight] {
            let size = egui::vec2(210.0, 80.0);
            let r = Rect::from_min_size(place(screen, size, c, &occupied).unwrap(), size);
            assert!(screen.contains_rect(r));
            assert!(r.max.x <= 370.0 || r.min.x >= 630.0);
            assert!(!occupied.iter().any(|o: &Rect| o.intersects(r)));
            occupied.push(r);
        }
    }
    #[test]
    fn oversized_keeps_caller_fallback() {
        let screen = Rect::from_min_size(pos2(0.0, 0.0), egui::vec2(800.0, 250.0));
        assert!(place(screen, egui::vec2(400.0, 60.0), Corner::TopLeft, &[]).is_none());
        assert!(place(screen, egui::vec2(150.0, 60.0), Corner::TopLeft, &[screen]).is_none());
    }
}
