(function () {
    "use strict";

    const AudioContextClass = window.AudioContext || window.webkitAudioContext;
    const decoded = new Map();
    const media = new Audio();
    media.preload = "auto";
    let context;
    let resumeAttempt;
    let currentSource;
    let latest = 0;
    let pending;
    let enableButton;
    let lastWarning;

    function usePlaybackSession() {
        // On iPadOS, use media playback routing rather than the ambient audio session.
        try {
            if (navigator.audioSession) navigator.audioSession.type = "playback";
        } catch {
            // Audio Session is optional. The audio APIs remain available.
        }
    }

    function activateAudio() {
        usePlaybackSession();
        if (!AudioContextClass) return;
        try {
            if (!context || context.state === "closed") {
                context = new AudioContextClass();
                decoded.clear();
            }
            if (context.state !== "running") resumeAttempt = context.resume().catch(() => {});
        } catch {
            context = undefined;
        }
    }

    function stopCurrent() {
        media.pause();
        if (!currentSource) return;
        const source = currentSource;
        currentSource = undefined;
        source.stop();
        source.disconnect();
    }

    function hideEnableButton() {
        if (enableButton) {
            enableButton.hidden = true;
            enableButton.textContent = "開啟語音";
        }
    }

    function showEnableButton() {
        if (!enableButton) {
            enableButton = document.createElement("button");
            enableButton.type = "button";
            enableButton.textContent = "開啟語音";
            Object.assign(enableButton.style, {
                position: "fixed", top: "60px", left: "50%", transform: "translateX(-50%)",
                zIndex: "100", background: "#214b3b", color: "#fff", border: "none",
                borderRadius: "8px", padding: "10px 17px", minHeight: "44px",
                fontSize: "16px", fontWeight: "600", cursor: "pointer"
            });
            enableButton.addEventListener("click", function () {
                if (!pending) return;
                activateAudio();
                stopCurrent();
                playMedia(pending, ++latest);
            });
            document.body.appendChild(enableButton);
        }
        enableButton.hidden = false;
    }

    function playMedia(selection, request) {
        media.src = "data:audio/mpeg;base64," + selection.base64;
        const play = media.play();
        if (!play) return;
        play.then(function () {
            if (request === latest) hideEnableButton();
        }, function (error) {
            if (request !== latest) return;
            showEnableButton();
            if (error.name !== "NotAllowedError") {
                enableButton.textContent = "重試語音";
                if (lastWarning !== error.name) console.warn("Menu voice playback:", error.name);
                lastWarning = error.name;
            }
        });
    }

    function decode(selection) {
        if (!decoded.has(selection.id)) {
            const bytes = Uint8Array.from(atob(selection.base64), char => char.charCodeAt(0));
            const result = new Promise((resolve, reject) => context.decodeAudioData(bytes.buffer, resolve, reject));
            decoded.set(selection.id, result);
            result.catch(() => {
                if (decoded.get(selection.id) === result) decoded.delete(selection.id);
            });
        }
        return decoded.get(selection.id);
    }

    async function play(id, base64) {
        const request = ++latest;
        const selection = { id, base64 };
        pending = selection;
        stopCurrent();
        hideEnableButton();
        if (context && context.state !== "running" && resumeAttempt) {
            await Promise.race([resumeAttempt, new Promise(resolve => setTimeout(resolve, 500))]);
        }
        if (request !== latest) return;
        if (!context || context.state !== "running") {
            playMedia(selection, request);
            return;
        }
        decode(selection).then(function (buffer) {
            if (request !== latest) return;
            if (!context || context.state !== "running") {
                playMedia(selection, request);
                return;
            }
            const source = context.createBufferSource();
            currentSource = source;
            source.buffer = buffer;
            source.connect(context.destination);
            source.onended = function () {
                if (currentSource === source) {
                    currentSource = undefined;
                    source.disconnect();
                }
            };
            source.start();
        }).catch(function () {
            if (request === latest) playMedia(selection, request);
        });
    }

    function activateFromCanvas(event) {
        const canvas = document.getElementById("canvas");
        if (event.isTrusted && canvas && canvas.contains(event.target)) activateAudio();
    }
    // Safari requires activation in the browser input handler, before the Godot UI callback.
    for (const event of ["pointerup", "touchend", "click", "keydown"]) {
        document.addEventListener(event, activateFromCanvas, { capture: true, passive: true });
    }
    window.wujieMenuVoice = { play };
}());
