<script lang="ts">
  import { untrack } from 'svelte'
  import { Heart } from '@lucide/svelte'
  import { bounce, api, path, type Game } from './arcade'
  import { tilt } from './tilt'
  let {
    game,
    saved,
    toggle,
    strength,
    angles,
  }: {
    game: Game
    saved: boolean
    toggle: () => void
    strength?: number
    angles?: { x: number; y: number }
  } = $props()
  function animateCard(node: HTMLElement) {
    const card = untrack(() => tilt(game.id)(node))
    $effect(() => card.position(strength))
    $effect(() => {
      if (angles) card.steer(angles.x, angles.y)
    })
    return card.destroy
  }
  const colors = [
    ['#6684fb', '#a9effe', '#5552bb', '#302952'],
    ['#46c2b1', '#eeffb5', '#57b482', '#214a53'],
    ['#fe8b81', '#ffdaae', '#eb696c', '#652e58'],
    ['#9582fa', '#ffcee7', '#a263bc', '#442866'],
    ['#ffad53', '#ffedac', '#eb8568', '#7a3850'],
    ['#66ccff', '#ddfff4', '#669fee', '#273a73'],
    ['#da78af', '#ffc5cf', '#b65e97', '#542a57'],
    ['#54c3d2', '#d5fac7', '#329daa', '#20456a'],
  ]
  let n = $derived(game.id % 8)
  let palette = $derived(colors[n])
  let url = $derived(`${api}/games_img/${path(game)}/`)
  let pixelArt = $derived(
    ['pixelated', 'crisp-edges'].includes(game.img_rendering ?? ''),
  )
  let failed = $state<Record<string, boolean>>({})
</script>

{#snippet artwork(type: string, layer?: string)}
  <picture>
    {#if !pixelArt}
      <source srcset={url + type + '.avif'} type="image/avif" />
    {/if}
    <img
      class={layer}
      src={url + type + '.webp'}
      alt=""
      onerror={() => (failed[type] = true)}
    />
  </picture>
{/snippet}

<article {@attach animateCard} style:--strength={strength}>
  <a
    href={'#game/' + path(game)}
    aria-label={'Play ' + game.title}
    style:image-rendering={game.img_rendering || 'auto'}
  >
    <div
      class="cover"
      style:background={`linear-gradient(${palette[0]},${palette[1]} 58%)`}
    >
      {#if failed.card}
        <svg viewBox="0 0 300 420" aria-hidden="true">
          <circle cx={n % 2 ? 227 : 70} cy="105" r="47" fill="#fffac2" />
          <g fill="#fff" opacity=".78"
            ><path
              d="M-10 123q8-32 32-23c8-39 66-48 75 1q26-6 33 22Z M196 173q6-21 25-16c9-34 52-39 61-6q15-4 27 22Z"
            />
            {#each [1, 2, 3, 4, 5, 6] as i}<path
                transform={`translate(${((i * 129 + n * 46) % 280) + 10} ${((i * 51 + n * 42) % 159) + 20}) scale(${i % 2 ? 0.6 : 1})`}
                d="M0-12Q1-1 10 0Q1 1 0 12Q-1 1-10 0Q-1-1 0-12"
              />{/each}</g
          >
          <path
            fill={palette[2]}
            d={n % 2
              ? 'M0 214Q61 175 155 255Q255 167 300 198V420H0Z'
              : 'M0 211L63 158L155 259L244 183L300 244V420H0Z'}
          />
          <path
            fill={palette[3]}
            d="M0 271Q100 218 197 269Q261 231 300 244V420H0Z"
          />
          <g fill={palette[1]} opacity=".65"
            ><ellipse cx="150" cy="278" rx="79" ry="9" /><ellipse
              cx="70"
              cy="294"
              rx="18"
              ry="3"
            /><ellipse cx="205" cy="300" rx="12" ry="3" /></g
          >
        </svg>
      {:else}{@render artwork('card')}{/if}
    </div>
    {#if !failed.char}{@render artwork('char', 'character')}
    {:else if failed.card}
      <svg class="character buddy" viewBox="0 0 160 150" aria-hidden="true">
        <g
          transform={`rotate(${n % 2 ? 10 : -10} 80 80)`}
          fill={['#fff9e1', '#c4ff90', '#ffca72', '#fff3fc'][n % 4]}
          stroke={palette[3]}
          stroke-width="5"
          stroke-linejoin="round"
          stroke-linecap="round"
        >
          {#if n % 4 === 0}<path
              d="M57 55C6 -10 68 -18 69 47M92 48C91 -17 155 -9 105 55"
            />
          {:else if n % 4 === 1}<path
              d="M80 52Q33 49 39 14Q75 11 80 52Q79 8 123 9Q127 44 80 52Z"
            />
          {:else if n % 4 === 2}<path d="M29 86L34 23L81 54L127 22L132 88Z" />
          {:else}<circle cx="42" cy="48" r="21" /><circle
              cx="118"
              cy="48"
              r="21"
            />{/if}
          <path
            d="M31 123C-2 91 33 41 80 41C138 41 154 100 129 123Q136 152 102 134H58Q23 149 31 123Z"
          />
          <path stroke-width="10" d="M56 81v5M104 81v5" /><path
            fill="none"
            d="M72 91q8 11 16 0"
          />
          <path stroke="#ff9888" stroke-width="9" d="M41 98h8M112 98h8" />
        </g>
      </svg>
    {/if}
    {#if !failed.title}{@render artwork('title', 'word')}
    {:else}<strong>{game.title}</strong>{/if}
  </a>
  <button
    {@attach bounce}
    class="btn btn-circle"
    aria-label={'Favorite ' + game.title}
    aria-pressed={saved}
    onclick={toggle}
    ><Heart size={20} fill={saved ? 'currentColor' : 'none'} /></button
  >
</article>

<style>
  article {
    position: relative;
    container-type: inline-size;
  }
  article:global([data-active]) {
    z-index: 1;
  }
  a {
    aspect-ratio: 5/7;
    display: flex;
    align-items: end;
    justify-content: center;
    position: relative;
    border-radius: 9cqw;
  }
  picture {
    display: contents;
  }
  .cover {
    position: absolute;
    inset: 0;
    overflow: hidden;
    border-radius: inherit;
    box-shadow: 0 10px 18px -9px #47294c55;
  }
  .cover img {
    width: 100%;
    height: 100%;
    object-fit: cover;
  }
  .cover:after {
    content: '';
    position: absolute;
    inset: 0;
    background: linear-gradient(transparent 63%, #130f2a88);
  }
  .cover,
  .character,
  .word,
  strong {
    /* The motion itself is in tilt.ts. The link keeps the pointer, so a layer
       that swings out from under it cannot make the hover flicker. */
    pointer-events: none;
    transition:
      opacity 0.3s,
      box-shadow 0.4s;
  }
  .character,
  .word,
  strong {
    position: absolute;
    width: 100%;
    object-fit: contain;
  }
  .character {
    max-height: 80%;
    opacity: 0;
  }
  .buddy {
    overflow: visible;
    width: 64%;
    bottom: 31%;
    opacity: 1;
  }
  .word,
  strong {
    padding: 6%;
    max-height: 42%;
  }
  strong {
    text-align: center;
    color: white;
    font: 600 15cqw/1.1 Fredoka;
    bottom: 6%;
    overflow: hidden;
    overflow-wrap: anywhere;
    text-shadow: 0 4px 0 #190c3644;
  }
  button {
    position: absolute;
    right: 6%;
    top: 4%;
    background: #fffaf4;
    color: #633f4a;
    border: none;
    width: clamp(32px, 15cqw, 42px);
    height: auto;
    aspect-ratio: 1;
  }
  button[aria-pressed='true'] {
    color: #eb445d;
  }
  article:global([data-active]) .cover {
    box-shadow: var(--shadow-x, 0) 28px 34px -12px #45284277;
  }
  article:global([data-active]) .character:not(.buddy) {
    opacity: var(--strength, 1);
  }
  :global(.orbit) .character {
    transition: none;
  }
  @media (prefers-reduced-motion: no-preference) {
    article:global([data-active]) :is(.character, .word, strong) {
      will-change: transform;
    }
  }
</style>
