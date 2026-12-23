<script lang="ts">
  import { onDestroy, untrack } from 'svelte'
  import { MediaQuery } from 'svelte/reactivity'
  import { ChevronLeft, ChevronRight, Smartphone } from '@lucide/svelte'
  import { gsap } from 'gsap'
  import GameCard from './GameCard.svelte'
  import { path, type Game } from './arcade'

  let {
    games,
    saved,
    toggle,
    selected = $bindable(),
  }: {
    games: Game[]
    saved: number[]
    toggle: (id: number) => void
    selected?: number
  } = $props()
  const reduced = new MediaQuery('(prefers-reduced-motion: reduce)')
  let track: HTMLElement
  let locked = $state(false)
  let approach = $state(0)
  function smooth(value: number) {
    const t = Math.min(1, Math.max(0, value))
    return t * t * (3 - 2 * t)
  }
  // Safari decides touch-action before pointermove, so arm the lock at snap
  // time. Keep native vertical scrolling while approaching the carousel.
  function watchSnap(node: HTMLElement) {
    function measure() {
      const top = node.getBoundingClientRect().top
      locked = top >= -8 && top <= 84 && window.scrollY > 0
      // Fade in across the last half viewport, not at the lock threshold.
      approach = smooth(1 - (top - 60) / (window.innerHeight * 0.5))
    }
    measure()
    window.addEventListener('scroll', measure, { passive: true })
    window.addEventListener('resize', measure)
    return () => {
      window.removeEventListener('scroll', measure)
      window.removeEventListener('resize', measure)
    }
  }
  let position = $state(0)
  let nearest = $derived(Math.round(position))
  const wrap = (i: number) => ((i % games.length) + games.length) % games.length
  let current = $derived(games[wrap(nearest)])
  let tween: gsap.core.Tween | undefined
  let drag:
    | {
        id: number
        x: number
        y: number
        start: number
        time: number
        axis: 'pending' | 'horizontal' | 'vertical'
        locked: boolean
      }
    | undefined
  let blockClick = false

  // Keep the logical position unbounded, wrapping only the game lookup. A
  // five-slot window lets both outer cards fade around the back of the ring.
  let slides = $derived.by(() => {
    const center = reduced.current ? nearest : position
    return (games.length === 1 ? [0] : [-2, -1, 0, 1, 2]).map((offset) => {
      const slot = nearest + offset
      const game = games[wrap(slot)]
      const delta = slot - center
      const distance = Math.abs(delta)
      const angle = delta * 1.36
      const depth = 1 - Math.cos(angle)
      const strength = smooth(1 - distance) * (reduced.current ? 1 : approach)
      return {
        slot,
        game,
        offset,
        strength,
        transform: `perspective(85vw) translate3d(${Math.sin(angle) * 56}vw,${depth * 4}%,${-depth * 44}vw) rotateY(${-Math.sin(angle) * 31}deg)`,
        opacity: Math.min(1, Math.max(0, (1.65 - distance) * 1.55)),
        z: Math.round(100 - distance * 30),
      }
    })
  })

  let previous: Game[] = []
  $effect(() => {
    const list = games
    tween?.kill()
    drag = undefined
    untrack(() => {
      const find = (from: Game[]) => from.findIndex((g) => g.id === selected)
      let index = find(list)
      if (
        index < 0 &&
        selected !== undefined &&
        wasSaved.includes(selected) &&
        !saved.includes(selected)
      ) {
        // Just removed from Favorites: let a neighbor take the same place.
        index = Math.min(find(previous), list.length - 1)
        selected = list[index]?.id
      }
      // Any other list without the selected game starts at the first card.
      position = Math.max(0, index)
      previous = list
    })
  })
  // Must follow the effect above, which compares against the old favorites.
  let wasSaved: number[] = []
  $effect(() => {
    wasSaved = saved
  })
  onDestroy(() => tween?.kill())
  function settle(target: number) {
    tween?.kill()
    selected = games[wrap(target)]?.id
    if (reduced.current) {
      position = target
      return
    }
    const state = { value: position }
    tween = gsap.to(state, {
      value: target,
      duration: 0.46,
      ease: 'power3.out',
      onUpdate() {
        position = state.value
      },
    })
  }
  function down(e: PointerEvent) {
    if (!e.isPrimary || e.button !== 0) return
    blockClick = false
    if (games.length < 2) return
    drag = {
      id: e.pointerId,
      x: e.clientX,
      y: e.clientY,
      start: position,
      time: e.timeStamp,
      axis: 'pending',
      locked,
    }
  }
  function move(e: PointerEvent) {
    if (!drag || e.pointerId !== drag.id) return
    const dx = e.clientX - drag.x
    const dy = e.clientY - drag.y
    if (drag.axis === 'pending') {
      if (Math.max(Math.abs(dx), Math.abs(dy)) < 10) return
      const vertical = Math.abs(dy) > Math.abs(dx) * (drag.locked ? 1.5 : 1)
      if (vertical && !drag.locked) {
        drag = undefined
        return
      }
      drag.axis = vertical ? 'vertical' : 'horizontal'
      blockClick = true
      track.setPointerCapture(e.pointerId)
      if (!vertical) tween?.kill()
    }
    if (drag.axis === 'horizontal')
      position = drag.start - dx / (track.clientWidth * 0.63)
  }
  function up(e: PointerEvent) {
    if (!drag || drag.id !== e.pointerId) return
    if (drag.axis === 'vertical' && e.type === 'pointerup') {
      const dy = e.clientY - drag.y
      if (dy >= 60 && dy > Math.abs(e.clientX - drag.x) * 1.5) {
        window.scrollTo({
          top: 0,
          behavior: reduced.current ? 'instant' : 'smooth',
        })
      }
    }
    if (drag.axis === 'horizontal') {
      const traveled = position - drag.start
      const flick =
        e.type === 'pointerup' &&
        e.timeStamp - drag.time < 300 &&
        Math.abs(traveled) > 0.08
      const step = flick || Math.abs(traveled) > 0.25 ? Math.sign(traveled) : 0
      settle(Math.abs(traveled) < 1 ? Math.round(drag.start) + step : nearest)
    }
    drag = undefined
  }
  function guard(e: MouseEvent) {
    if (blockClick && e.detail !== 0) {
      e.preventDefault()
      e.stopPropagation()
      blockClick = false
    }
  }

  const sensor = window.DeviceOrientationEvent as
    | (typeof DeviceOrientationEvent & {
        requestPermission?: () => Promise<string>
      })
    | undefined
  let enabled = $state(false),
    pending = $state(false),
    notice = $state('')
  let angles = $state({ x: 0, y: 0 })
  async function enableTilt() {
    notice = ''
    if (enabled) {
      enabled = false
      return
    }
    if (!isSecureContext || !sensor) {
      notice = 'Tilt needs HTTPS and a motion sensor.'
      return
    }
    pending = true
    try {
      if (
        sensor.requestPermission &&
        (await sensor.requestPermission()) !== 'granted'
      ) {
        notice = 'Tilt permission denied. You can still swipe.'
        return
      }
      enabled = true
    } catch {
      notice = 'Tilt unavailable. You can still swipe.'
    } finally {
      pending = false
    }
  }
  $effect(() => {
    if (!enabled || reduced.current) return
    let zero: { x: number; y: number } | undefined
    const wait = setTimeout(() => {
      notice = 'No motion detected. You can still swipe.'
      enabled = false
    }, 4000)
    const clamp = gsap.utils.clamp(-1, 1)
    function orient(e: DeviceOrientationEvent) {
      if (e.gamma === null || e.beta === null) return
      clearTimeout(wait)
      zero ??= { x: e.gamma, y: e.beta }
      angles = {
        x: clamp((e.gamma - zero.x) / 22),
        y: clamp((e.beta - zero.y) / 22),
      }
    }
    window.addEventListener('deviceorientation', orient)
    return () => {
      clearTimeout(wait)
      window.removeEventListener('deviceorientation', orient)
      angles = { x: 0, y: 0 }
    }
  })
</script>

<section
  class="orbit"
  {@attach watchSnap}
  aria-label="Game carousel"
  aria-roledescription="carousel"
>
  {#if games.length > 1}
    <small>Swipe to browse · Tap to play</small>
  {/if}
  <div
    class="track"
    style:touch-action={locked && games.length > 1
      ? 'pinch-zoom'
      : 'pan-y pinch-zoom'}
    role="group"
    aria-label="Swipe between games"
    bind:this={track}
    onpointerdown={down}
    onpointermove={move}
    onpointerup={up}
    onpointercancel={up}
    onclickcapture={guard}
    ondragstart={(e) => e.preventDefault()}
  >
    {#each slides as item (item.slot + ':' + item.game.id)}
      <div
        class="slot"
        style:transform={item.transform}
        style:opacity={item.opacity}
        style:z-index={item.z}
      >
        <div inert={item.offset !== 0}>
          <GameCard
            game={item.game}
            saved={saved.includes(item.game.id)}
            toggle={() => toggle(item.game.id)}
            strength={item.strength}
            angles={item.strength > 0 ? angles : undefined}
          />
        </div>
        {#if Math.abs(item.offset) === 1}
          <button
            class="neighbor"
            aria-label={'Show ' + item.game.title}
            tabindex="-1"
            onclick={() => settle(item.slot)}
          ></button>
        {/if}
      </div>
    {/each}
  </div>
  <nav aria-label="Choose a game">
    {#if games.length > 1}<button
        class="btn btn-circle"
        aria-label="Previous game"
        onclick={() => settle(nearest - 1)}><ChevronLeft /></button
      >{/if}
    <div aria-live="polite" aria-atomic="true">
      <a href={'#game/' + path(current)}>{current.title}</a><small
        >{wrap(nearest) + 1} / {games.length}</small
      >
    </div>
    {#if games.length > 1}<button
        class="btn btn-circle"
        aria-label="Next game"
        onclick={() => settle(nearest + 1)}><ChevronRight /></button
      >{/if}
  </nav>
  {#if !reduced.current}
    <button
      class="btn tilt"
      aria-pressed={enabled}
      disabled={pending}
      onclick={enableTilt}
      ><Smartphone size={18} />{enabled ? 'Tilt on' : 'Enable tilt'}</button
    >
    {#if notice}<small role="status">{notice}</small>{/if}
  {/if}
</section>

<style>
  .orbit {
    width: 100vw;
    margin-inline: calc(50% - 50vw);
    overflow: clip;
    display: flex;
    flex-direction: column;
    align-items: center;
    padding-bottom: 24px;
  }
  .track {
    display: grid;
    place-items: center;
    width: 100%;

    user-select: none;
    -webkit-user-select: none;
    -webkit-touch-callout: none;
    isolation: isolate;
    padding: clamp(42px, 8svh, 90px) 0 28px;
  }
  .slot {
    grid-area: 1/1;
    width: min(61vw, 38svh, 310px);
    position: relative;
    will-change: transform;
  }
  .neighbor {
    position: absolute;
    inset: 0;
    border-radius: 10%;
  }
  nav {
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 12px;
    width: 90%;
    margin: 6px 0 20px;
    text-align: center;
  }
  nav div {
    width: min(55vw, 280px);
    min-width: 0;
  }
  nav a {
    display: block;
    font: 600 26px/1.2 Fredoka;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }
  small {
    color: #876673;
    font-size: 14px;
  }
  .tilt {
    height: 40px;
    font-size: 14px;
  }
  .tilt[aria-pressed='true'] {
    background: #ffe5de;
    border-color: #ffc8bb;
  }
</style>
