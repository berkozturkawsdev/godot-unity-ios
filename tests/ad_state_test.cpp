#include "../src/ad_state.h"
#include <cassert>

int main() {
    AdState rewarded, other;
    bool fullscreen = false;
    assert(!rewarded.begin_show(fullscreen));
    assert(rewarded.begin_load());
    assert(!rewarded.begin_load());
    assert(rewarded.loaded());
    assert(!rewarded.begin_load());
    assert(rewarded.begin_show(fullscreen));
    assert(!rewarded.begin_show(fullscreen));
    assert(other.begin_load() && other.loaded());
    assert(!other.begin_show(fullscreen));
    assert(!rewarded.finish(false, fullscreen));
    assert(!fullscreen && rewarded.state == AdState::IDLE);
    assert(!rewarded.finish(true, fullscreen));
    assert(rewarded.begin_load() && rewarded.loaded());
    assert(rewarded.begin_show(fullscreen));
    assert(rewarded.finish(true, fullscreen));
    assert(!rewarded.finish(true, fullscreen));
    assert(!rewarded.loaded());
    assert(other.expire() && other.state == AdState::FAILED);
    assert(other.begin_load());
    other.fail();
    assert(other.state == AdState::FAILED && other.begin_load());
}
