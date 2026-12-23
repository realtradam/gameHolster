<script lang="ts">
  import { Dices } from '@lucide/svelte'
  let { random, disabled }: { random: () => void; disabled: boolean } = $props()
</script>

<section class="welcome">
  <svg viewBox="0 0 680 240" aria-hidden="true">
    <defs>
      <path id="spark" d="M0 -17Q2 -3 15 0Q2 3 0 17Q-2 3 -15 0Q-2 -3 0 -17" />
      <path
        id="cloud"
        d="M0 0C-19 0 -17 -24 3 -23C9 -53 50 -57 58 -24C83 -31 95 0 74 0Z"
      />
    </defs>
    <g fill="#fff9de"
      ><use href="#cloud" x="120" y="128" /><use
        href="#cloud"
        x="585"
        y="71"
      /><use href="#cloud" transform="translate(271 55) scale(.53)" /></g
    >
    <path fill="#ffc776" d="M0 250Q200 106 352 210Q570 99 720 144V250Z" />
    <path fill="#ffa774" d="M175 250Q275 165 454 218Q645 139 700 184V250Z" />
    <g fill="white"
      ><use href="#spark" x="80" y="54" /><use
        href="#spark"
        x="259"
        y="155"
      /><use href="#spark" x="598" y="146" /></g
    >
    <g fill="#ff9055"
      ><use href="#spark" x="220" y="77" /><use
        href="#spark"
        x="539"
        y="62"
      /></g
    >
    <g
      transform="rotate(7 420 145)"
      stroke="#542f38"
      stroke-width="5"
      stroke-linejoin="round"
      stroke-linecap="round"
    >
      <path
        fill="#fff9ee"
        d="M358 199C297 176 304 107 358 85C317 4 380 -9 398 73Q417 70 435 76C465 -13 527 18 472 92C530 130 509 189 474 201L483 271H341Z"
      />
      <path
        stroke="#ffb29d"
        stroke-width="12"
        d="M373 46l10 21M474 48l-12 22"
      />
      <g fill="#ffb19c" stroke="none"
        ><ellipse cx="355" cy="152" rx="16" ry="10" /><ellipse
          cx="472"
          cy="152"
          rx="16"
          ry="10"
        /></g
      >
      <path stroke-width="12" d="M371 129v7M454 129v7" />
      <path fill="#fe8071" d="M398 140q15 4 30 0c-1 28 -29 28 -30 0Z" />
      <path
        fill="#ff745c"
        d="M349 238Q353 176 377 177H448Q474 177 479 239Q477 259 452 231H377Q350 258 349 238Z"
      />
      <path d="M375 201h21M385 191v20" stroke-width="8" /><circle
        cx="437"
        cy="206"
        r="4"
      /><circle cx="450" cy="193" r="4" />
      <path
        fill="#fff9ee"
        d="M350 240c-33 -4 -14 -57 9 -39q17 17 -9 39ZM479 240c32 -5 17 -55 -8 -39q-17 18 8 39Z"
      />
      <path
        stroke="#ed7451"
        stroke-width="7"
        d="M525 115l19 -12M531 134l24 1M306 108l-16 -9"
      />
    </g>
  </svg>
  <div>
    <h1>Ready to play?</h1>
    <button class="btn primary" onclick={random} {disabled}
      ><Dices /> Surprise me</button
    >
  </div>
</section>

<style>
  .welcome {
    background: linear-gradient(110deg, #ffe6a1, #ffdb7b);
    border-radius: 34px;
    position: relative;
    overflow: hidden;
    padding: 42px 5%;
  }
  div {
    position: relative;
    width: fit-content;
  }
  svg {
    position: absolute;
    height: 100%;
    right: 0;
    bottom: 0;
    max-width: none;
  }
  h1 {
    font-size: clamp(38px, 5vw, 68px);
    margin-bottom: 22px;
    color: #532e37;
    line-height: 1.1;
    letter-spacing: -0.025em;
  }
  @media (max-width: 900px) {
    svg {
      right: -70px;
      height: 88%;
    }
  }
  @media (max-width: 650px) {
    svg {
      height: auto;
      width: min(94%, 490px);
      right: -17%;
    }
    h1 {
      font-size: clamp(28px, 6vw, 38px);
      max-width: 4em;
    }
    .welcome {
      padding: 26px 6%;
    }
    button.btn.primary {
      font-size: 14px;
      padding: 0 12px;
    }
  }
</style>
