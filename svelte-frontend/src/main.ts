import { mount } from 'svelte'
import '@fontsource-variable/nunito/index.css'
import '@fontsource/fredoka/latin-600.css'
import './style.css'
import App from './App.svelte'
if (location.pathname === '/closewindow') location.replace('/#studio')
else mount(App, { target: document.getElementById('app')! })
