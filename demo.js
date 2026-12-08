const audio = document.querySelector(".demo audio");
const player = document.querySelector(".demo-player");
const button = player.querySelector("button");
const icon = button.querySelector(".player-icon");
const time = button.querySelector(".player-time");
const waveform = player.querySelector(".wave");
const heights = [9, 15, 24, 34, 19, 29, 13, 6, 12, 23, 31, 25, 14, 6, 9, 21, 30, 38, 23, 16, 10, 5, 12, 20, 29, 17, 11, 6];
const bars = heights.map(height => {
  const bar = document.createElement("i");
  bar.style.height = `${height}px`;
  waveform.append(bar);
  return bar;
});
const reduceMotion = matchMedia("(prefers-reduced-motion: reduce)");
let frame;

function update() {
  const playing = !audio.paused && !audio.ended;
  const progress = audio.duration ? audio.currentTime / audio.duration : 0;
  const elapsed = Math.floor(audio.currentTime);
  time.textContent = `${Math.floor(elapsed / 60)}:${String(elapsed % 60).padStart(2, "0")}`;
  icon.textContent = playing ? "Ⅱ" : "▶";
  button.setAttribute("aria-label", playing ? "Pause sample voice note" : "Play sample voice note");
  bars.forEach((bar, index) => bar.classList.toggle("heard", (index + 1) / bars.length <= progress));
  cancelAnimationFrame(frame);
  if (playing && !reduceMotion.matches) frame = requestAnimationFrame(update);
}

button.addEventListener("click", async () => {
  if (!audio.paused) {
    audio.pause();
    return;
  }
  try {
    await audio.play();
  } catch {
    player.hidden = true;
    audio.hidden = false;
    audio.focus();
  }
});

for (const event of ["play", "pause", "timeupdate", "ended"]) audio.addEventListener(event, update);
audio.hidden = true;
player.hidden = false;
update();
