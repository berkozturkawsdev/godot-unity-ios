#pragma once

// Owned exclusively by the iOS main queue, including the shared fullscreen flag.
struct AdState {
    enum State { IDLE, LOADING, READY, SHOWING, FAILED };
    State state = IDLE;

    bool begin_load() {
        if (state == LOADING || state == READY || state == SHOWING) return false;
        state = LOADING;
        return true;
    }
    bool loaded() {
        if (state != LOADING) return false;
        state = READY;
        return true;
    }
    bool begin_show(bool &fullscreen) {
        if (state != READY || fullscreen) return false;
        state = SHOWING;
        fullscreen = true;
        return true;
    }
    bool finish(bool completed, bool &fullscreen) {
        if (state != SHOWING) return false;
        state = IDLE;
        fullscreen = false;
        return completed;
    }
    bool expire() {
        if (state != READY) return false;
        state = FAILED;
        return true;
    }
    void fail() { state = FAILED; }
};
