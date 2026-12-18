use std::cell::UnsafeCell;
use std::sync::atomic::{AtomicBool, AtomicU32, AtomicUsize, Ordering::*};

#[repr(C)]
#[derive(Copy, Clone, Default, Debug, PartialEq)]
pub struct AmEvent {
    pub kind: i16,
    pub a: i32,
    pub b: i32,
    pub c: i16,
    pub d: i16,
}

// Multiple producers reserve independent slots. The sole consumer stops
// at an unpublished slot instead of waiting for a suspended producer.
struct Slot {
    ready: AtomicBool,
    value: UnsafeCell<AmEvent>,
}
// A producer owns the cell until release publication. The consumer owns it
// until it releases head, which must be acquired before reuse.
unsafe impl Sync for Slot {}
struct Ring<const N: usize> {
    head: AtomicUsize,
    tail: AtomicUsize,
    slots: [Slot; N],
}
impl<const N: usize> Ring<N> {
    const fn new() -> Self {
        Self {
            head: AtomicUsize::new(0),
            tail: AtomicUsize::new(0),
            slots: [const {
                Slot {
                    ready: AtomicBool::new(false),
                    value: UnsafeCell::new(AmEvent {
                        kind: 0,
                        a: 0,
                        b: 0,
                        c: 0,
                        d: 0,
                    }),
                }
            }; N],
        }
    }
    fn push(&self, event: AmEvent, limit: usize) -> bool {
        let mut pos = self.tail.load(Relaxed);
        loop {
            if pos.wrapping_sub(self.head.load(Acquire)) >= limit {
                return false;
            }
            match self
                .tail
                .compare_exchange_weak(pos, pos.wrapping_add(1), Relaxed, Relaxed)
            {
                Ok(_) => break,
                Err(current) => pos = current,
            }
        }
        let slot = &self.slots[pos % N];
        unsafe {
            *slot.value.get() = event;
        }
        slot.ready.store(true, Release);
        true
    }
    // Private, single consumer only.
    unsafe fn pop(&self) -> Option<AmEvent> {
        let pos = self.head.load(Relaxed);
        let slot = &self.slots[pos % N];
        if !slot.ready.load(Acquire) {
            return None;
        }
        let event = *slot.value.get();
        slot.ready.store(false, Relaxed);
        self.head.store(pos.wrapping_add(1), Release);
        Some(event)
    }
}
static EVENTS: Ring<16384> = Ring::new();
#[no_mangle]
pub extern "C" fn am_push(event: AmEvent, release: bool) -> bool {
    EVENTS.push(event, if release { 16384 } else { 15360 })
}
/// Single consumer. Pass a writable event pointer.
#[no_mangle]
pub unsafe extern "C" fn am_pop(out: *mut AmEvent) -> bool {
    if out.is_null() {
        return false;
    }
    if let Some(e) = EVENTS.pop() {
        out.write(e);
        true
    } else {
        false
    }
}

#[repr(C)]
#[derive(Default, Debug, PartialEq)]
pub struct AmDelta {
    pub x: f64,
    pub y: f64,
}
#[no_mangle]
pub extern "C" fn am_look(x: f64, y: f64, dt: f64) -> AmDelta {
    let r = x.hypot(y);
    if !r.is_finite() || r <= 0.10 || !dt.is_finite() {
        return AmDelta::default();
    }
    let magnitude = ((r.min(1.) - 0.10) / 0.90).powi(3);
    let gain = magnitude * 1080. * dt.clamp(0., 0.05) / r;
    AmDelta {
        x: x * gain,
        y: -y * gain,
    }
}

// Each input source controls one bit. Camera motion never modifies ownership.
static BUTTONS: [AtomicU32; 8] = [const { AtomicU32::new(0) }; 8];
#[no_mangle]
pub extern "C" fn am_button(button: u32, source: u32, down: bool) -> bool {
    let Some(state) = BUTTONS.get(button as usize) else {
        return false;
    };
    let Some(bit) = 1u32.checked_shl(source) else {
        return false;
    };
    if down {
        state.fetch_or(bit, AcqRel) == 0
    } else {
        state.fetch_and(!bit, AcqRel) == bit
    }
}
#[no_mangle]
pub extern "C" fn am_reset_button(button: u32) -> bool {
    BUTTONS
        .get(button as usize)
        .is_some_and(|v| v.swap(0, AcqRel) != 0)
}
// UIKit owns the timer and storage. The sequence prevents late releases after
// a second tap, focus loss or a cursor grab change.
#[repr(C)]
#[derive(Default)]
pub struct AmTap {
    pub sequence: u64,
    pub button_plus_one: u32,
}
/// Main thread, zero-initialized caller-owned state. A negative button cancels.
/// Returns the previous tap button to release or -1.
#[no_mangle]
pub unsafe extern "C" fn am_tap_begin(state: *mut AmTap, button: i32) -> i32 {
    let Some(s) = state.as_mut() else { return -1 };
    let previous = s.button_plus_one as i32 - 1;
    s.sequence = s.sequence.wrapping_add(1);
    s.button_plus_one = if (0..8).contains(&button) {
        button as u32 + 1
    } else {
        0
    };
    previous
}
/// Returns the button to release or -1 for a stale timer.
#[no_mangle]
pub unsafe extern "C" fn am_tap_end(state: *mut AmTap, sequence: u64) -> i32 {
    let Some(s) = state.as_mut() else { return -1 };
    if s.sequence != sequence {
        return -1;
    }
    let button = s.button_plus_one as i32 - 1;
    s.button_plus_one = 0;
    button
}
#[repr(C)]
#[derive(Default)]
pub struct AmSwipe {
    pub remainder: f64,
    pub active: bool,
}
/// Main thread. Caller owns state, zero it at the start of each pan.
#[no_mangle]
pub unsafe extern "C" fn am_swipe(state: *mut AmSwipe, dy: f64) -> f64 {
    let Some(s) = state.as_mut() else { return 0. };
    if !dy.is_finite() {
        return 0.;
    }
    s.active = true;
    s.remainder += dy.clamp(-240., 240.) / 12.;
    let lines = s.remainder.trunc();
    s.remainder -= lines;
    lines
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn tap_change_and_cancellation() {
        let mut t = AmTap::default();
        unsafe {
            assert_eq!(am_tap_begin(&mut t, 1), -1);
            let first = t.sequence;
            assert_eq!(am_tap_begin(&mut t, 0), 1);
            let second = t.sequence;
            assert_eq!(am_tap_end(&mut t, first), -1);
            assert_eq!(am_tap_end(&mut t, second), 0);
            assert_eq!(am_tap_end(&mut t, second), -1);
            am_tap_begin(&mut t, 1);
            let pending = t.sequence;
            assert_eq!(am_tap_begin(&mut t, -1), 1);
            assert_eq!(am_tap_end(&mut t, pending), -1);
        }
    }
    #[test]
    fn camera() {
        assert_eq!(am_look(0.03, 0.04, 1.), AmDelta::default());
        assert!((am_look(1., 0., 1. / 60.).x - 18.).abs() < 1e-9);
        assert_eq!(am_look(0., 1., 50.).y, -54.);
    }
    #[test]
    fn concurrent() {
        let q = Ring::<64>::new();
        std::thread::scope(|s| {
            for id in 0..4 {
                s.spawn({
                    let q = &q;
                    move || {
                        for i in 0..2000 {
                            while !q.push(
                                AmEvent {
                                    a: id,
                                    b: i,
                                    ..Default::default()
                                },
                                64,
                            ) {
                                std::thread::yield_now()
                            }
                        }
                    }
                });
            }
            let mut next = [0; 4];
            for _ in 0..8000 {
                loop {
                    if let Some(e) = unsafe { q.pop() } {
                        assert_eq!(e.b, next[e.a as usize]);
                        next[e.a as usize] += 1;
                        break;
                    }
                    std::thread::yield_now();
                }
            }
            assert_eq!(next, [2000; 4]);
        });
    }
    #[test]
    fn buttons() {
        for b in 0..3 {
            assert!(am_button(b, 1, true));
            assert!(!am_button(b, 2, true));
            assert!(!am_button(b, 1, false));
            assert!(am_button(b, 2, false));
            assert!(!am_reset_button(b));
        }
    }
    #[test]
    fn scrolling() {
        let mut s = AmSwipe::default();
        unsafe {
            assert_eq!(am_swipe(&mut s, 7.), 0.);
            assert_eq!(am_swipe(&mut s, 6.), 1.);
            assert_eq!(am_swipe(&mut s, -14.), -1.);
        }
    }
}
