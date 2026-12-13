// OpenSCAD Parameter Editor with 3D Renderer

// Model list = repository models + admin-added ones (/api/models). Signed-in
// admins also get draft models, so the request carries the token when present.
async function fetchModelList() {
    const opts = { cache: 'no-cache' };
    const res = (typeof Auth !== 'undefined' && Auth.isAuthenticated())
        ? await Auth.fetchWithAuth('/api/models', opts)
        : await fetch('/api/models', opts);
    if (!res.ok) throw new Error('HTTP ' + res.status);
    return res.json();
}
window.fetchModelList = fetchModelList;

// Repository models live under models/; admin-added ones are served from their assetBase.
function modelAssetUrl(model, rel) {
    return (model.assetBase || 'models/') + rel;
}

class ParameterEditor {
    constructor() {
        this.config = null;
        this.aiConfig = null;
        this.currentModel = null;
        this.parameters = {};
        this.originalCode = '';
        this.dependencyFiles = [];
        this.worker = null;
        this.currentGlbUrl = null;
        this.codeModified = false;   // true when admin has hand-edited the SCAD textarea

        // Dependency system
        this.autoLink = true;
        this.dependencyGraph = {};
        this.dependentParams = new Set();
        this.validationWarnings = [];

        // "Chat with this model": conversation for the open model, and the last render error
        // shown to the user (sent along so the AI can explain it).
        this.chatHistory = [];
        this.chatBusy = false;
        this.lastRenderError = '';

        this.init();
    }

    async init() {
        // Load model configuration
        await this.loadConfiguration();

        // Setup event listeners
        this.setupEventListeners();

        // Populate model selector
        this.populateModelSelector();

        // Set up parameter help tooltips (body-level, never clipped by panels)
        this.setupParamTooltips();

        // Set up save/load config UI (wired after auth ready)
        this.setupConfigPanel();

        // Re-render parameter controls in the new language (keeps current values)
        window.addEventListener('i18n:change', () => {
            if (this.currentModel && this.currentModel.parameters) {
                this.generateParameterControls(this.currentModel.parameters);
                const nameEl = document.getElementById('model-name');
                const descEl = document.getElementById('model-description');
                if (nameEl) nameEl.textContent = this.locField(this.currentModel, 'name');
                if (descEl) descEl.textContent = this.locField(this.currentModel, 'description');
                this.renderModelLinks(this.currentModel);
                this.renderModelLimits(this.currentModel);
            }
        });

        // Listen for auth events
        window.addEventListener('auth:login', () => this.onAuthChange());
        window.addEventListener('auth:logout', () => this.onAuthChange());
    }

    onAuthChange() {
        const user = Auth.getUser();
        const configsPanel = document.getElementById('saved-configs-panel');
        const editCodeBtn = document.getElementById('edit-code-btn');
        const showLogBtn = document.getElementById('show-log-btn');
        const isAdmin = user && user.role === 'admin';
        if (user) {
            this.loadConfigList();
            if (configsPanel && this.currentModel) configsPanel.style.display = 'block';
            if (editCodeBtn) editCodeBtn.style.display = isAdmin ? 'inline-block' : 'none';
            if (showLogBtn) showLogBtn.style.display = isAdmin ? 'inline-block' : 'none';
        } else {
            if (configsPanel) configsPanel.style.display = 'none';
            const select = document.getElementById('saved-config-select');
            if (select) select.innerHTML = '<option value="">-- Select saved config --</option>';
            if (editCodeBtn) editCodeBtn.style.display = 'none';
            if (showLogBtn) showLogBtn.style.display = 'none';
            // Close editor and log if open when logged out
            this.setCodeEditorOpen(false);
            this.setScadLogOpen(false);
        }
    }

    setCodeEditorOpen(open) {
        const container = document.getElementById('editor-container');
        const btn = document.getElementById('edit-code-btn');
        if (!container) return;
        if (open) {
            container.classList.add('open');
            if (btn) btn.textContent = 'Hide Code';
        } else {
            container.classList.remove('open');
            if (btn) btn.textContent = 'Edit Code';
        }
    }

    toggleCodeEditor() {
        const container = document.getElementById('editor-container');
        if (!container) return;
        this.setCodeEditorOpen(!container.classList.contains('open'));
    }

    setScadLogOpen(open) {
        const container = document.getElementById('scad-log-container');
        const btn = document.getElementById('show-log-btn');
        if (!container) return;
        if (open) {
            container.classList.add('open');
            if (btn) btn.textContent = 'Hide Log';
        } else {
            container.classList.remove('open');
            if (btn) btn.textContent = 'Show Log';
        }
    }

    toggleScadLog() {
        const container = document.getElementById('scad-log-container');
        if (!container) return;
        this.setScadLogOpen(!container.classList.contains('open'));
    }

    appendScadLog(text, cssClass) {
        const pre = document.getElementById('scad-log');
        if (!pre) return;
        // Clear placeholder on first real entry
        if (pre.querySelector('.log-empty')) pre.innerHTML = '';
        const span = document.createElement('span');
        if (cssClass) span.className = cssClass;
        span.textContent = text;
        pre.appendChild(span);
        pre.scrollTop = pre.scrollHeight;
    }

    clearScadLog() {
        const pre = document.getElementById('scad-log');
        if (pre) pre.innerHTML = '<span class="log-empty">No render yet.</span>';
    }

    async loadConfiguration() {
        try {
            this.config = await fetchModelList();
            this.updateStatus(t('st.configLoaded'), 'success');
        } catch (error) {
            this.updateStatus(t('st.configLoadError', { msg: error.message }), 'error');
            console.error('Error loading configuration:', error);
        }
    }


    // Viewer toolbar: zoom, pan mode, fullscreen, grid — all drive <model-viewer>.
    setupViewerControls() {
        const viewer = document.getElementById('viewer');

        const zoomBy = (factor) => {
            const orbit = viewer.getCameraOrbit();
            orbit.radius *= factor;
            viewer.cameraOrbit = orbit.toString();
        };
        document.getElementById('zoom-in-btn').addEventListener('click', () => zoomBy(0.8));
        document.getElementById('zoom-out-btn').addEventListener('click', () => zoomBy(1.25));

        const fsTarget = viewer.closest('.hf-viewer-card') || viewer;
        document.getElementById('fullscreen-btn').addEventListener('click', () => {
            if (document.fullscreenElement) {
                document.exitFullscreen();
            } else if (fsTarget.requestFullscreen) {
                fsTarget.requestFullscreen();
            }
        });

        // Pan mode: while active, left-drag moves the camera target instead of orbiting.
        const panBtn = document.getElementById('pan-btn');
        this.panMode = false;
        let panLast = null;

        panBtn.addEventListener('click', () => {
            this.panMode = !this.panMode;
            panBtn.classList.toggle('active', this.panMode);
            viewer.style.cursor = this.panMode ? 'grab' : '';
            viewer.style.touchAction = this.panMode ? 'none' : '';
        });

        // Capture-phase listeners run before model-viewer's internal canvas
        // handlers, so stopPropagation() suppresses its orbit behaviour.
        viewer.addEventListener('pointerdown', (e) => {
            if (!this.panMode || e.button !== 0) return;
            e.stopPropagation();
            panLast = { x: e.clientX, y: e.clientY };
            viewer.setPointerCapture(e.pointerId);
            viewer.style.cursor = 'grabbing';
        }, true);

        viewer.addEventListener('pointermove', (e) => {
            if (!panLast) return;
            e.stopPropagation();
            const dx = e.clientX - panLast.x;
            const dy = e.clientY - panLast.y;
            panLast = { x: e.clientX, y: e.clientY };

            const orbit = viewer.getCameraOrbit();
            const target = viewer.getCameraTarget();
            const fovRad = viewer.getFieldOfView() * Math.PI / 180;
            const perPx = 2 * orbit.radius * Math.tan(fovRad / 2) / viewer.clientHeight;

            const sinT = Math.sin(orbit.theta), cosT = Math.cos(orbit.theta);
            const sinP = Math.sin(orbit.phi), cosP = Math.cos(orbit.phi);
            const right = { x: cosT, y: 0, z: -sinT };
            const up = { x: -cosP * sinT, y: sinP, z: -cosP * cosT };

            const x = target.x - (dx * right.x - dy * up.x) * perPx;
            const y = target.y - (dx * right.y - dy * up.y) * perPx;
            const z = target.z - (dx * right.z - dy * up.z) * perPx;
            viewer.cameraTarget = `${x}m ${y}m ${z}m`;
            viewer.jumpCameraToGoal();
        }, true);

        const endPan = (e) => {
            if (!panLast) return;
            e.stopPropagation();
            panLast = null;
            viewer.style.cursor = this.panMode ? 'grab' : '';
        };
        viewer.addEventListener('pointerup', endPan, true);
        viewer.addEventListener('pointercancel', endPan, true);
    }

    populateModelSelector() {
        const select = document.getElementById('model-select');
        select.innerHTML = '<option value="">-- Select a model --</option>';

        if (this.config && this.config.models) {
            this.config.models.forEach(model => {
                const option = document.createElement('option');
                option.value = model.id;
                option.textContent = model.draft ? `${model.name} (${t('dash.draft')})` : model.name;
                select.appendChild(option);
            });
        }
    }

    setupEventListeners() {
        document.getElementById('model-select').addEventListener('change', (e) => {
            this.loadModel(e.target.value);
        });

        document.getElementById('reset-btn').addEventListener('click', () => {
            this.resetParameters();
        });

        this.setupViewerControls();

        document.getElementById('render-btn').addEventListener('click', () => {
            this.renderPreview();
        });

        document.getElementById('export-btn').addEventListener('click', () => {
            this.exportSTL();
        });

        document.getElementById('ai-suggest-btn').addEventListener('click', () => {
            this.getAISuggestions();
        });

        const chatForm = document.getElementById('model-chat-form');
        const chatInput = document.getElementById('model-chat-input');
        if (chatForm && chatInput) {
            chatForm.addEventListener('submit', (e) => { e.preventDefault(); this.sendChatMessage(); });
            chatInput.addEventListener('keydown', (e) => {
                if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); this.sendChatMessage(); }
            });
            document.getElementById('model-chat-clear')?.addEventListener('click', () => this.resetChat());
        }

        const baselineSelect = document.getElementById('baseline-select');
        const baselineApply = document.getElementById('baseline-apply-btn');
        if (baselineSelect && baselineApply) {
            baselineSelect.addEventListener('change', () => {
                baselineApply.disabled = !baselineSelect.value;
            });
            baselineApply.addEventListener('click', () => this.applyPopulationBaseline());
        }

        document.getElementById('edit-code-btn').addEventListener('click', () => {
            this.toggleCodeEditor();
        });

        document.getElementById('show-log-btn').addEventListener('click', () => {
            this.toggleScadLog();
        });

        document.getElementById('scad-log-clear-btn').addEventListener('click', () => {
            this.clearScadLog();
        });

        document.getElementById('editor-revert-btn').addEventListener('click', () => {
            this.revertEditorToParameters();
        });

        document.getElementById('editor').addEventListener('input', () => {
            const user = Auth.getUser();
            if (user && user.role === 'admin') {
                this.codeModified = true;
                const badge = document.getElementById('editor-modified-badge');
                if (badge) badge.style.display = 'inline';
            }
        });
    }

    async loadModel(modelId) {
        // A new model starts a new conversation, and the last baseline report no longer applies.
        if (modelId !== this.currentModel?.id) { this.resetChat(); this.hideBaselineReport(); }
        if (!modelId) {
            this.clearModel();
            return;
        }

        const model = this.config.models.find(m => m.id === modelId);
        if (!model) {
            this.updateStatus(t('st.modelNotFound'), 'error');
            return;
        }

        this.currentModel = model;
        this.parameters = {};
        this.dependencyFiles = [];
        this.codeModified = false;
        const badge = document.getElementById('editor-modified-badge');
        if (badge) badge.style.display = 'none';

        // Initialize parameters with default values
        model.parameters.forEach(param => {
            this.parameters[param.name] = param.initial;
        });

        // Build dependency graph
        this.buildDependencyGraph(model.parameters);

        // Load OpenSCAD file
        try {
            // no-cache: revalidate the model source so edits to a .scad reach
            // returning browsers instead of a stale cached copy (same reason as
            // the models-config.json fetch).
            const response = await fetch(modelAssetUrl(model, model.file), { cache: 'no-cache' });
            this.originalCode = await response.text();

            // Load dependency files.
            // Each entry is either a string "rel/path.ext" or an object
            // { url: "server/path.ext", path: "wasm_flat_name.ext" } — the
            // object form lets files live in subdirs on the server while the
            // WASM virtual FS sees them at a flat root path (avoiding the
            // ErrnoError that occurs when writing to a non-existent subdir).
            const deps = model.dependencies || [];
            this.dependencyFiles = await Promise.all(deps.map(async (dep) => {
                const serverPath = typeof dep === 'string' ? dep : dep.url;
                const wasmPath  = typeof dep === 'string' ? dep : (dep.path || dep.url);
                const isBinary = /\.(stl|amf|3mf|off|obj)$/i.test(serverPath);
                if (isBinary) {
                    // Pass URL so the worker fetches it directly as ArrayBuffer.
                    return { path: `/${wasmPath}`, url: modelAssetUrl(model, serverPath) };
                }
                const r = await fetch(modelAssetUrl(model, serverPath), { cache: 'no-cache' });
                return { path: `/${wasmPath}`, content: await r.text() };
            }));

            // Display model info
            this.displayModelInfo(model);

            // Generate parameter controls
            this.generateParameterControls(model.parameters);

            // Update editor
            this.updateEditor();

            this.updateStatus(t('st.modelLoaded', { name: model.name, btn: t('cfg.render') }), 'success');

            // Refresh saved configs list for this model
            if (typeof Auth !== 'undefined') this.loadConfigList();
        } catch (error) {
            this.updateStatus(t('st.modelFileError', { msg: error.message }), 'error');
            console.error('Error loading model:', error);
        }
    }

    clearModel() {
        this.currentModel = null;
        this.parameters = {};
        this.originalCode = '';
        this.renderMaterials(null);

        // Clear viewer
        const viewer = document.getElementById('viewer');
        if (viewer.src) {
            viewer.src = '';
        }

        document.getElementById('model-info').style.display = 'none';
        document.getElementById('ai-assistant').style.display = 'none';
        const chat = document.getElementById('model-chat');
        if (chat) chat.style.display = 'none';
        const aiEmpty = document.getElementById('ai-empty-state');
        if (aiEmpty) aiEmpty.style.display = 'block';
        document.getElementById('parameters').innerHTML = `
            <p style="color: #666; text-align: center; padding: 2rem;">
                Select a model to edit its parameters
            </p>
        `;
        const colorContainer = document.getElementById('color-parameters');
        if (colorContainer) {
            colorContainer.innerHTML = `<p class="empty-state">${t('cfg.colorsSelect')}</p>`;
        }
        document.getElementById('editor').value = '';
        this.updateStatus(t('cfg.ready'), '');
    }

    displayModelInfo(model) {
        const infoDiv = document.getElementById('model-info');
        document.getElementById('model-name').textContent = this.locField(model, 'name');
        document.getElementById('model-description').textContent = this.locField(model, 'description');
        // models still in development upstream (model.experimental) carry a badge by the name
        const expEl = document.getElementById('model-experimental');
        if (expEl) expEl.hidden = !model.experimental;
        this.renderModelLinks(model);
        this.renderModelLimits(model);
        infoDiv.style.display = 'block';

        // Show AI assistant and saved configs panel (if authenticated)
        document.getElementById('ai-assistant').style.display = 'block';
        const aiEmpty = document.getElementById('ai-empty-state');
        if (aiEmpty) aiEmpty.style.display = 'none';
        const configsPanel = document.getElementById('saved-configs-panel');
        if (configsPanel && typeof Auth !== 'undefined' && Auth.isAuthenticated()) {
            configsPanel.style.display = 'block';
        }
        this.loadPopulationBaselines();
    }

    generateParameterControls(parameters) {
        const container = document.getElementById('parameters');
        const colorContainer = document.getElementById('color-parameters');

        // Colour params live in their own "Colors" tab; everything else in Parameters.
        const colorParams = parameters.filter(p => p.type === 'color');
        const mainParams = parameters.filter(p => p.type !== 'color');

        // Group the main parameters by their declared group.
        const groups = {};
        mainParams.forEach(param => {
            if (!groups[param.group]) {
                groups[param.group] = [];
            }
            groups[param.group].push(param);
        });

        // Generate HTML for the Parameters tab
        let html = '';
        for (const [groupName, params] of Object.entries(groups)) {
            html += `<div class="param-group">`;

            // Add auto-link toggle to Anthropometric group
            if (groupName === 'Anthropometric') {
                html += `
                    <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px;">
                        <h3>${this.tGroup(groupName)}</h3>
                        <label class="auto-link-toggle">
                            <input type="checkbox" id="auto-link" ${this.autoLink ? 'checked' : ''}>
                            <span>Auto-link</span>
                        </label>
                    </div>
                `;
            } else {
                html += `<h3>${this.tGroup(groupName)}</h3>`;
            }

            params.forEach(param => {
                html += this.generateParameterControl(param);
            });

            html += '</div>';
        }

        // Add warnings area
        html += '<div id="param-warnings"></div>';

        container.innerHTML = html;

        // Colors tab: one swatch per colourable part (flat — labels distinguish them).
        if (colorContainer) {
            if (colorParams.length) {
                let chtml = `<div class="param-group"><p class="param-caption" style="margin-bottom:12px">${t('cfg.colorsIntro')}</p>`;
                colorParams.forEach(param => { chtml += this.generateParameterControl(param); });
                chtml += '</div>';
                colorContainer.innerHTML = chtml;
            } else {
                colorContainer.innerHTML = `<p class="empty-state">${t('cfg.colorsNone')}</p>`;
            }
        }
        this.renderMaterials(this.currentModel);

        // Wire auto-link toggle
        const autoLinkCheckbox = document.getElementById('auto-link');
        if (autoLinkCheckbox) {
            autoLinkCheckbox.addEventListener('change', (e) => {
                this.autoLink = e.target.checked;
            });
        }

        // Add event listeners to parameter controls
        parameters.forEach(param => {
            const input = document.getElementById(`param-${param.name}`);
            if (input) {
                input.addEventListener('change', () => {
                    this.updateParameter(param.name, input);
                });
                input.addEventListener('input', () => {
                    this.updateParameter(param.name, input);
                });
            }
        });

        this.renderFixedChoices();
        const chat = document.getElementById('model-chat');
        if (chat) chat.style.display = '';

        // Initial validation display
        this.validateParameters();
    }

    setupParamTooltips() {
        // Single reusable tooltip element appended to <body> so it is never
        // clipped by the scrollable parameter panel (overflow: auto).
        let tip = document.getElementById('param-tooltip');
        if (!tip) {
            tip = document.createElement('div');
            tip.id = 'param-tooltip';
            tip.setAttribute('role', 'tooltip');
            document.body.appendChild(tip);
        }

        const show = (icon) => {
            const text = icon.getAttribute('data-help');
            if (!text) return;
            tip.textContent = text;
            tip.style.display = 'block';
            // Position above the icon, centered, clamped to the viewport.
            const r = icon.getBoundingClientRect();
            const tr = tip.getBoundingClientRect();
            const margin = 8;
            let left = r.left + r.width / 2 - tr.width / 2;
            left = Math.max(margin, Math.min(left, window.innerWidth - tr.width - margin));
            let top = r.top - tr.height - margin;
            let placement = 'top';
            if (top < margin) { top = r.bottom + margin; placement = 'bottom'; } // flip below if no room
            tip.style.left = `${left}px`;
            tip.style.top = `${top}px`;
            tip.dataset.placement = placement;
            tip.classList.add('visible');
        };
        const hide = () => {
            tip.classList.remove('visible');
            tip.style.display = 'none';
        };

        // Event delegation: controls are re-rendered whenever a model loads.
        document.addEventListener('mouseover', (e) => {
            const icon = e.target.closest && e.target.closest('.param-help');
            if (icon) show(icon);
        });
        document.addEventListener('mouseout', (e) => {
            if (e.target.closest && e.target.closest('.param-help')) hide();
        });
        document.addEventListener('focusin', (e) => {
            const icon = e.target.closest && e.target.closest('.param-help');
            if (icon) show(icon);
        });
        document.addEventListener('focusout', (e) => {
            if (e.target.closest && e.target.closest('.param-help')) hide();
        });
    }

    escapeAttr(str) {
        return String(str)
            .replace(/&/g, '&amp;')
            .replace(/"/g, '&quot;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;');
    }

    // Return obj[base + '_<lang>'] when the active language has a translation,
    // otherwise the English base field. Used for model/param text in models-config.json.
    locField(obj, base) {
        const lang = (window.I18n && I18n.getLang && I18n.getLang()) || 'en';
        if (lang && lang !== 'en') {
            const v = obj[base + '_' + lang];
            if (v != null && v !== '') return v;
        }
        return obj[base];
    }

    // Translate a parameter group heading via translations.js, falling back to the raw name.
    tGroup(g) {
        const key = 'cfg.group.' + g;
        const v = (window.t ? t(key) : g);
        return v === key ? g : v;
    }

    formatParamName(name) {
        // "palm_breadth_mm" → "Palm Breadth (in mm)"
        // "show_palm"       → "Show Palm"
        // "assembled"       → "Assembled"
        const hasMm = name.endsWith('_mm');
        const base = hasMm ? name.slice(0, -3) : name;
        const words = base.split('_').filter(Boolean)
            .map(w => w.charAt(0).toUpperCase() + w.slice(1))
            .join(' ');
        return hasMm ? `${words} (in mm)` : words;
    }

    generateParameterControl(param) {
        const value = this.parameters[param.name];
        const label = this.locField(param, 'label') || this.formatParamName(param.name);
        const caption = this.locField(param, 'caption');
        const linkIndicator = param.dependsOn ? `<span class="param-dep-indicator" title="Driven by ${this.formatParamName(param.dependsOn)}">⇠</span>` : '';
        const helpText = this.locField(param, 'help') || caption;
        const helpIcon = helpText
            ? `<span class="param-help" tabindex="0" role="button" aria-label="${this.escapeAttr(helpText)}" data-help="${this.escapeAttr(helpText)}">ⓘ</span>`
            : '';

        let controlHtml = '';

        if (param.type === 'boolean') {
            controlHtml = `
                <div class="param-item">
                    <div class="param-label">
                        <span class="param-name">${label}${linkIndicator}${helpIcon}</span>
                        <span class="param-value" id="value-${param.name}">${value}</span>
                    </div>
                    <div class="param-caption">${caption}</div>
                    <div class="checkbox-container">
                        <input type="checkbox" id="param-${param.name}" ${value ? 'checked' : ''}>
                        <label for="param-${param.name}">${t('cfg.enable')}</label>
                    </div>
                </div>
            `;
        } else if (param.type === 'number') {
            if (param.min !== undefined && param.max !== undefined) {
                controlHtml = `
                    <div class="param-item">
                        <div class="param-label">
                            <span class="param-name">${label}${linkIndicator}${helpIcon}</span>
                            <span class="param-value" id="value-${param.name}">${value}</span>
                        </div>
                        <div class="param-caption">${caption}</div>
                        <input type="range"
                               id="param-${param.name}"
                               class="param-control"
                               min="${param.min}"
                               max="${param.max}"
                               step="${param.step || 1}"
                               value="${value}"
                               style="--range-pct: ${((value - param.min) / (param.max - param.min) * 100).toFixed(1)}%">
                        <div style="display: flex; justify-content: space-between; margin-top: 0.25rem; font-size: 0.75rem; color: #999;">
                            <span>${param.min}</span>
                            <span>${param.max}</span>
                        </div>
                    </div>
                `;
            } else {
                controlHtml = `
                    <div class="param-item">
                        <div class="param-label">
                            <span class="param-name">${label}${linkIndicator}${helpIcon}</span>
                            <span class="param-value" id="value-${param.name}">${value}</span>
                        </div>
                        <div class="param-caption">${caption}</div>
                        <input type="number"
                               id="param-${param.name}"
                               class="param-control"
                               step="${param.step || 1}"
                               value="${value}">
                    </div>
                `;
            }
        } else if (param.type === 'enum') {
            const options = param.options.map(opt =>
                `<option value="${opt.value}" ${String(value) === String(opt.value) ? 'selected' : ''}>${this.locField(opt, 'label')}</option>`
            ).join('');
            controlHtml = `
                <div class="param-item">
                    <div class="param-label">
                        <span class="param-name">${label}${linkIndicator}${helpIcon}</span>
                    </div>
                    <div class="param-caption">${caption}</div>
                    <select id="param-${param.name}" class="param-control">${options}</select>
                </div>
            `;
        } else if (param.type === 'color') {
            // Native colour swatch. Reuses the generic change/input wiring: the value
            // is a "#rrggbb" string that flows through updateEditor as a quoted SCAD
            // colour, so the preview repaints and the choice is baked into 3MF export.
            const hex = /^#[0-9a-fA-F]{6}$/.test(String(value)) ? String(value) : '#cccccc';
            controlHtml = `
                <div class="param-item">
                    <div class="param-label">
                        <span class="param-name">${label}${linkIndicator}${helpIcon}</span>
                        <span class="param-value" id="value-${param.name}">${value}</span>
                    </div>
                    <div class="param-caption">${caption}</div>
                    <div class="color-control">
                        <input type="color"
                               id="param-${param.name}"
                               class="param-color"
                               value="${hex}">
                        <span class="color-swatch-hex">${hex}</span>
                    </div>
                </div>
            `;
        } else if (param.type === 'string') {
            controlHtml = `
                <div class="param-item">
                    <div class="param-label">
                        <span class="param-name">${label}${linkIndicator}${helpIcon}</span>
                        <span class="param-value" id="value-${param.name}">${value}</span>
                    </div>
                    <div class="param-caption">${caption}</div>
                    <input type="text"
                           id="param-${param.name}"
                           class="param-control"
                           value="${value}">
                </div>
            `;
        }

        return controlHtml;
    }

    // "Learn more" links under the model description (model.links: [{label, label_pt, url}]) —
    // assembly instructions, the original project page… Built with DOM calls, http(s) only.
    renderModelLinks(model) {
        const list = document.getElementById('model-links');
        if (!list) return;
        list.replaceChildren();
        const links = (Array.isArray(model?.links) ? model.links : [])
            .filter(l => l && typeof l.url === 'string' && /^https?:\/\//i.test(l.url));
        for (const l of links) {
            const a = document.createElement('a');
            a.href = l.url; a.target = '_blank'; a.rel = 'noopener noreferrer';
            a.textContent = `${this.locField(l, 'label') || l.url} ↗`;
            const li = document.createElement('li');
            li.appendChild(a); list.appendChild(li);
        }
        list.style.display = links.length ? '' : 'none';
    }

    // "Limits and when to choose" notes (model.limits / limits_pt: one string per line),
    // inside the model info section, which starts closed: reading them is optional.
    renderModelLimits(model) {
        const box = document.getElementById('model-limits');
        const list = document.getElementById('model-limits-list');
        if (!box || !list) return;
        const lines = this.modelLimits(model);
        list.replaceChildren(...lines.map(text => {
            const li = document.createElement('li');
            li.textContent = text;
            return li;
        }));
        box.style.display = lines.length ? '' : 'none';
    }

    // Recommended materials, below the colours: the parts whose material the model's
    // source states (model.parts[].material), the source's general note, the non-printed
    // items (model.hardware) and the sources. Parts without a stated material are summed
    // up in one line rather than listed one by one. Built with DOM calls (text only).
    renderMaterials(model) {
        const panel = document.getElementById('materials-panel');
        if (!panel) return;
        const parts = Array.isArray(model?.parts) ? model.parts : [];
        const withMat = parts.filter(p => this.locField(p, 'material'));
        const hardware = this.locList(model, 'hardware');
        const note = model ? this.locField(model, 'materialsNote') : '';
        const sources = (Array.isArray(model?.materialsSources) ? model.materialsSources : [])
            .filter(s => s && /^https?:\/\//i.test(s.url || ''));
        if (!model || (!withMat.length && !hardware.length && !note)) {
            panel.hidden = true;
            panel.replaceChildren();
            return;
        }
        const el = (tag, cls, text) => {
            const e = document.createElement(tag);
            if (cls) e.className = cls;
            if (text != null) e.textContent = text;
            return e;
        };
        const kids = [el('h4', null, t('mat.title'))];
        if (note) kids.push(el('p', null, note));
        if (withMat.length) {
            const ul = el('ul', 'materials-list');
            for (const p of withMat) {
                const li = el('li');
                li.append(el('span', 'mat-part', this.locField(p, 'name') || p.id), el('span', 'mat-val', this.locField(p, 'material')));
                ul.appendChild(li);
            }
            kids.push(ul);
        }
        if (withMat.length < parts.length) {
            kids.push(el('p', 'mat-rest', t(withMat.length ? 'mat.restNotStated' : 'mat.noneStated')));
        }
        if (hardware.length) {
            kids.push(el('h5', null, t('mat.hardware')));
            const ul = el('ul', 'hardware-list');
            hardware.forEach(h => ul.appendChild(el('li', null, h)));
            kids.push(ul);
        }
        if (sources.length) {
            const p = el('p', 'mat-src', t('mat.source') + ' ');
            sources.forEach((s, i) => {
                const a = el('a', null, `${this.locField(s, 'label') || s.url} ↗`);
                a.href = s.url; a.target = '_blank'; a.rel = 'noopener noreferrer';
                if (i) p.append('; ');
                p.appendChild(a);
            });
            kids.push(p);
        }
        panel.replaceChildren(...kids);
        panel.hidden = false;
    }

    // An array field in the UI language (field_<lang> when present), else the English one.
    locList(obj, base) {
        const lang = (window.I18n && I18n.getLang && I18n.getLang()) || 'en';
        const v = (lang !== 'en' && Array.isArray(obj?.[base + '_' + lang]) && obj[base + '_' + lang].length)
            ? obj[base + '_' + lang] : obj?.[base];
        return (Array.isArray(v) ? v : []).filter(s => typeof s === 'string' && s.trim());
    }

    modelLimits(model) {
        const lang = (window.I18n && I18n.getLang && I18n.getLang()) || 'en';
        const pick = lang !== 'en' && Array.isArray(model?.['limits_' + lang]) && model['limits_' + lang].length
            ? model['limits_' + lang] : model?.limits;
        return (Array.isArray(pick) ? pick : []).filter(s => typeof s === 'string' && s.trim());
    }

    // Choices the user makes before asking the AI: which side (role:"laterality") and which
    // variant of the device (role:"variant", e.g. the limb level). They are facts about the
    // person, so they are shown at the top of the AI tab, mirrored with the same control in
    // the Parameters tab, kept out of what the AI may set, and stated to it as fixed.
    fixedChoiceParams() {
        return (this.currentModel?.parameters || [])
            .filter(p => (p.role === 'laterality' || p.role === 'variant') && p.type === 'enum' && Array.isArray(p.options));
    }

    renderFixedChoices() {
        const box = document.getElementById('ai-fixed-choices');
        if (!box) return;
        const params = this.fixedChoiceParams();
        if (!params.length) { box.style.display = 'none'; box.innerHTML = ''; return; }
        const tr = (k, d) => { const v = window.t ? t(k) : d; return v === k ? d : v; };
        box.innerHTML = `<p class="ai-fixed-title">${tr('cfg.aiFixedTitle', 'About the prosthesis')}</p>
            <p class="ai-description">${tr('cfg.aiFixedHint', 'Choose these first. The AI takes them as given and does not change them.')}</p>` +
            params.map(p => `<div class="ai-provider-group">
                <label for="ai-choice-${p.name}">${this.locField(p, 'label') || this.formatParamName(p.name)}</label>
                <select id="ai-choice-${p.name}" data-param="${p.name}">${p.options.map(o =>
                    `<option value="${o.value}" ${String(this.parameters[p.name]) === String(o.value) ? 'selected' : ''}>${this.locField(o, 'label')}</option>`).join('')}</select>
            </div>`).join('');
        box.style.display = '';
        box.querySelectorAll('select').forEach(sel => sel.addEventListener('change', () => {
            // Go through the Parameters-tab control so the change behaves exactly like one made there.
            const main = document.getElementById(`param-${sel.dataset.param}`);
            if (!main) return;
            main.value = sel.value;
            main.dispatchEvent(new Event('change', { bubbles: true }));
        }));
    }

    buildDependencyGraph(parameters) {
        this.dependencyGraph = {};
        this.dependentParams.clear();

        parameters.forEach(param => {
            if (param.drives && param.drives.length > 0) {
                this.dependencyGraph[param.name] = param.drives;
            }
            if (param.dependsOn) {
                this.dependentParams.add(param.name);
            }
        });
    }

    setParameterValue(name, value) {
        this.parameters[name] = value;

        const aiChoice = document.getElementById(`ai-choice-${name}`);
        if (aiChoice) aiChoice.value = String(value);

        const input = document.getElementById(`param-${name}`);
        if (input) {
            if (input.type === 'checkbox') {
                input.checked = value;
            } else {
                input.value = value;
            }

            if (input.type === 'color') {
                const hexLabel = input.parentElement?.querySelector('.color-swatch-hex');
                if (hexLabel) hexLabel.textContent = value;
            }

            if (input.type === 'range') {
                const pct = ((value - parseFloat(input.min)) / (parseFloat(input.max) - parseFloat(input.min))) * 100;
                input.style.setProperty('--range-pct', `${pct}%`);
            }
        }

        const valueDisplay = document.getElementById(`value-${name}`);
        if (valueDisplay) {
            valueDisplay.textContent = value;
        }
    }

    validateParameters() {
        this.validationWarnings = [];

        if (!this.currentModel) return this.validationWarnings;

        this.currentModel.parameters.forEach(param => {
            const val = this.parameters[param.name];

            // Bounds checking
            if (param.type === 'number') {
                if (param.min !== undefined && val < param.min) {
                    this.validationWarnings.push(`${this.formatParamName(param.name)}: ${val} is below minimum ${param.min}`);
                }
                if (param.max !== undefined && val > param.max) {
                    this.validationWarnings.push(`${this.formatParamName(param.name)}: ${val} exceeds maximum ${param.max}`);
                }
            }

            // Ratio checking (advisory only)
            if (param.dependsOn && param.ratio) {
                const sourceVal = this.parameters[param.dependsOn];
                if (sourceVal && typeof sourceVal === 'number') {
                    const expectedVal = sourceVal * param.ratio;
                    const deviation = Math.abs(val - expectedVal) / expectedVal;
                    if (deviation > 0.30) {
                        const percentOff = Math.round(deviation * 100);
                        this.validationWarnings.push(`${this.formatParamName(param.name)}: ${percentOff}% off typical ratio to ${this.formatParamName(param.dependsOn)}`);
                    }
                }
            }
        });

        this.showValidationWarnings();
        return this.validationWarnings;
    }

    showValidationWarnings() {
        const warningsDiv = document.getElementById('param-warnings');
        if (!warningsDiv) return;

        if (this.validationWarnings.length === 0) {
            warningsDiv.innerHTML = '';
            return;
        }

        let html = this.validationWarnings.map(w =>
            `<p class="param-warning">⚠️ ${w}</p>`
        ).join('');
        warningsDiv.innerHTML = html;
    }

    updateParameter(paramName, input) {
        let value;

        if (input.type === 'checkbox') {
            value = input.checked;
        } else if (input.type === 'number' || input.type === 'range') {
            value = parseFloat(input.value);
        } else if (input.type === 'select-one') {
            const raw = input.value;
            if (raw === 'true')  value = true;
            else if (raw === 'false') value = false;
            else if (!isNaN(raw) && raw !== '') value = parseFloat(raw);
            else value = raw;
        } else {
            value = input.value;
        }

        // Find param definition for bounds checking
        const paramDef = this.currentModel?.parameters.find(p => p.name === paramName);
        if (paramDef && paramDef.type === 'number') {
            if (paramDef.min !== undefined) value = Math.max(paramDef.min, value);
            if (paramDef.max !== undefined) value = Math.min(paramDef.max, value);
        }

        this.setParameterValue(paramName, value);

        // Handle auto-link cascade: update any parameters that depend on this one
        if (this.autoLink && this.dependencyGraph[paramName]) {
            this.dependencyGraph[paramName].forEach(dep => {
                const drivenParamDef = this.currentModel?.parameters.find(p => p.name === dep.param);
                if (drivenParamDef) {
                    let newVal = value * dep.ratio;
                    if (drivenParamDef.min !== undefined) newVal = Math.max(drivenParamDef.min, newVal);
                    if (drivenParamDef.max !== undefined) newVal = Math.min(drivenParamDef.max, newVal);
                    this.setParameterValue(dep.param, newVal);

                    // Flash indicator
                    const control = document.getElementById(`param-${dep.param}`);
                    if (control) {
                        control.classList.add('auto-updated');
                        setTimeout(() => control.classList.remove('auto-updated'), 300);
                    }
                }
            });
        }

        // Update editor
        this.updateEditor();

        // Validate and show warnings
        this.validateParameters();

        // Auto-render on parameter change with debouncing
        clearTimeout(this.renderTimeout);
        this.renderTimeout = setTimeout(() => {
            this.renderPreview();
        }, 1500);
    }

    updateEditor() {
        if (!this.currentModel) return;

        // When admin has hand-edited the code, don't overwrite their changes.
        if (this.codeModified) return;

        let code = this.originalCode;

        // Replace parameter values in the code
        this.currentModel.parameters.forEach(param => {
            const paramValue = this.parameters[param.name];

            // Match parameter declarations at the beginning of a line (with possible whitespace)
            // Use negative lookahead to ensure we're not matching comparison operators (==)
            const pattern = new RegExp(
                `^(\\s*${param.name}\\s*=(?!=)\\s*)[^;]+;`,
                'gm'
            );

            if (code.match(pattern)) {
                const needsQuotes = param.type === 'string' || param.type === 'color' ||
                    (param.type === 'enum' && typeof paramValue === 'string');
                const scadValue = needsQuotes ? `"${paramValue}"` : paramValue;
                code = code.replace(pattern, `$1${scadValue};`);
            }
        });

        // Append top-level render call for library-style files (no built-in call)
        if (this.currentModel.renderCall) {
            code += '\n' + this.currentModel.renderCall + '\n';
        }

        document.getElementById('editor').value = code;
    }

    revertEditorToParameters() {
        this.codeModified = false;
        const badge = document.getElementById('editor-modified-badge');
        if (badge) badge.style.display = 'none';
        this.updateEditor();
    }

    resetParameters() {
        if (!this.currentModel) return;

        this.currentModel.parameters.forEach(param => {
            this.parameters[param.name] = param.initial;

            const input = document.getElementById(`param-${param.name}`);
            if (input) {
                if (input.type === 'checkbox') {
                    input.checked = param.initial;
                } else {
                    input.value = param.initial;
                }
            }

            const valueDisplay = document.getElementById(`value-${param.name}`);
            if (valueDisplay) {
                valueDisplay.textContent = param.initial;
            }
        });

        this.updateEditor();
        this.renderPreview();
        this.updateStatus(t('st.paramsReset'), 'success');
    }

    // note: optional summary of what triggered this render (e.g. a population baseline
    // applied); it leads the status line so the render result does not hide it.
    async renderPreview(note = '') {
        if (!this.currentModel) {
            this.updateStatus(t('st.noModel'), 'error');
            return;
        }

        const code = document.getElementById('editor').value;
        this.showLoading(true);
        this.updateStatus(t('st.rendering'), '');

        try {
            // Cancel any pending stale timeout and terminate previous worker
            clearTimeout(this._renderAbortTimeout);
            if (this.worker) {
                this.worker.terminate();
                this.worker = null;
            }

            this.worker = new Worker('openscad-worker.js');

            const isAdmin = Auth.getUser()?.role === 'admin';
            if (isAdmin) this.clearScadLog();

            const resultPromise = new Promise((resolve, reject) => {
                this.worker.onmessage = (e) => {
                    if (e.data.result) {
                        resolve(e.data.result);
                    } else if (e.data.stderr) {
                        console.log('OpenSCAD stderr:', e.data.stderr);
                        if (isAdmin) {
                            const cls = /WARNING/i.test(e.data.stderr) ? 'log-warning' : 'log-stderr';
                            this.appendScadLog(e.data.stderr + '\n', cls);
                        }
                    } else if (e.data.stdout) {
                        console.log('OpenSCAD stdout:', e.data.stdout);
                        if (isAdmin) this.appendScadLog(e.data.stdout + '\n', 'log-stdout');
                    }
                };

                this.worker.onerror = (error) => {
                    reject(error);
                };

                this._renderAbortTimeout = setTimeout(() => {
                    reject(new Error('Rendering timeout (>120s)'));
                }, 120000);
            });

            // Per-model backend override: model config may specify renderBackend
            // ('manifold' default, '' to omit the flag and let WASM pick, 'cgal' for tolerance)
            const backendFlag = (this.currentModel && this.currentModel.renderBackend !== undefined)
                ? this.currentModel.renderBackend
                : 'manifold';
            const backendArgs = backendFlag ? ['--backend', backendFlag] : [];

            const useArchiveLibraries = !!(this.currentModel && this.currentModel.mountArchives);

            this.worker.postMessage({
                inputs: [
                    {path: '/input.scad', content: code},
                    ...(this.dependencyFiles || []),
                ],
                args: [
                    '/input.scad',
                    '-o', '/output.off',
                    '--export-format', 'off',
                    ...backendArgs,
                ],
                outputPaths: ['/output.off'],
                mountArchives: useArchiveLibraries
            });

            // Wait for result
            const result = await resultPromise;
            clearTimeout(this._renderAbortTimeout);

            // Clean up old URL
            if (this.currentGlbUrl) {
                URL.revokeObjectURL(this.currentGlbUrl);
            }

            // Check if we have output
            if (result.outputs && result.outputs.length > 0) {
                const offData = result.outputs[0][1];
                console.log('OFF data length:', offData?.length);

                // Parse colored OFF (COFF) and convert to multi-material GLB
                const offText = new TextDecoder().decode(offData);
                try {
                    const glbBlob = await this.convertOFFtoGLB(offText);
                    console.log('Created GLB blob, size:', glbBlob.size);

                    // Clean up old URL
                    if (this.currentGlbUrl) {
                        URL.revokeObjectURL(this.currentGlbUrl);
                    }

                    this.currentGlbUrl = URL.createObjectURL(glbBlob);

                    // Update model viewer
                    const viewer = document.getElementById('viewer');
                    this._holdViewerCamera(viewer);
                    const statusMsg = `${note ? note + ' · ' : ''}${t('st.rendered', { ms: Math.round(result.elapsedMillis) })}`;
                    // Report the overall size once the new model is in the viewer, so a
                    // re-sizing (e.g. after AI suggestions) is visible as numbers too.
                    viewer.addEventListener('load', () => {
                        if (viewer.src !== this.currentGlbUrl) return;
                        const d = viewer.getDimensions?.();
                        if (!d) return;
                        const mm = [d.x, d.y, d.z].map(v => Math.round(v)).join(' × ');
                        this.updateStatus(`${statusMsg} · ${mm} mm`, 'success');
                    }, { once: true });
                    viewer.src = this.currentGlbUrl;

                    this.updateStatus(statusMsg, 'success');
                } catch (e) {
                    console.error('GLB conversion error:', e);
                    this.updateStatus(t('st.glbError', { msg: e.message }), 'error');
                }
            } else {
                const assertMsg = this._scadAssertMessage(result);
                const errMsg = result.error || (result.mergedOutputs || [])
                    .filter(m => m.stderr || m.error)
                    .map(m => m.stderr || m.error)
                    .join(' ') || 'No output generated';
                this.updateStatus(assertMsg || String(errMsg).substring(0, 120), 'error');
                console.error('OpenSCAD error:', result);
            }

        } catch (error) {
            this.updateStatus(t('st.renderError', { msg: error.message }), 'error');
            console.error('Rendering error:', error);
        } finally {
            this.showLoading(false);
        }
    }

    // <model-viewer> frames every new model to its own bounding box (camera radius, target and
    // field of view all 'auto'), so a hand re-rendered smaller — e.g. after AI sizing for a
    // child — filled the view exactly as before and looked unchanged. While the same model is
    // re-rendered, pin the camera where it is so a size change shows; a new model is framed afresh.
    _holdViewerCamera(viewer) {
        const modelId = this.currentModel?.id;
        if (modelId && modelId === this._framedModelId && viewer.loaded) {
            const o = viewer.getCameraOrbit();
            const t = viewer.getCameraTarget();
            // 'auto' radius limits follow the model's size and would clamp the held radius.
            viewer.minCameraOrbit = 'auto auto 0m';
            viewer.maxCameraOrbit = `auto auto ${Math.max(o.radius * 20, 10000)}m`;
            viewer.fieldOfView = `${viewer.getFieldOfView()}deg`;
            viewer.cameraOrbit = `${o.theta}rad ${o.phi}rad ${o.radius}m`;
            viewer.cameraTarget = `${t.x}m ${t.y}m ${t.z}m`;
        } else {
            for (const a of ['camera-orbit', 'camera-target', 'field-of-view', 'min-camera-orbit', 'max-camera-orbit']) {
                viewer.removeAttribute(a);
            }
        }
        this._framedModelId = modelId;
    }

    // A model that checks its own dimensional relationships stops with
    // `assert(cond, "message")` when a combination of measurements cannot be
    // built. OpenSCAD then writes no output file, and the generic failure
    // ("Failed to read output file") hides the reason. Pull the model's own
    // message out of stderr so the user sees what to change.
    _scadAssertMessage(result) {
        const text = ((result && result.mergedOutputs) || [])
            .map(m => m.stderr || '').join('\n');
        const m = text.match(/Assertion '[\s\S]*?' failed: "([\s\S]*?)"(?: in file|\s*$)/m);
        return m ? `Model cannot be built with these values: ${m[1]}`.substring(0, 300) : '';
    }

    // ── 3MF → GLB pipeline ────────────────────────────────────────────────────

    // Extract 3D/3dmodel.model XML from a 3MF ZIP (Uint8Array).
    // Handles ZIP64 entries where compSize in the local header is 0xFFFFFFFF
    // and the real size lives in the ZIP64 extra field (header ID 0x0001).
    async extract3MFXml(zipBytes) {
        const view = new DataView(zipBytes.buffer, zipBytes.byteOffset, zipBytes.byteLength);
        let pos = 0;
        while (pos <= zipBytes.byteLength - 30) {
            if (view.getUint32(pos, true) !== 0x04034b50) { pos++; continue; }
            const compMethod = view.getUint16(pos +  8, true);
            let   compSize   = view.getUint32(pos + 18, true);
            const fnameLen   = view.getUint16(pos + 26, true);
            const extraLen   = view.getUint16(pos + 28, true);
            const fname = new TextDecoder().decode(zipBytes.subarray(pos + 30, pos + 30 + fnameLen));

            // ZIP64: real sizes are in the extra field when the standard field is 0xFFFFFFFF
            if (compSize === 0xFFFFFFFF) {
                const extraStart = pos + 30 + fnameLen;
                let ep = extraStart;
                while (ep + 4 <= extraStart + extraLen) {
                    const hdrId  = view.getUint16(ep, true);
                    const blkSz  = view.getUint16(ep + 2, true);
                    if (hdrId === 0x0001 && blkSz >= 16) {
                        // 8 bytes original size, 8 bytes compressed size
                        compSize = Number(view.getBigUint64(ep + 12, true));
                        break;
                    }
                    ep += 4 + blkSz;
                }
            }

            const dataStart = pos + 30 + fnameLen + extraLen;
            if (fname === '3D/3dmodel.model') {
                const compData = zipBytes.subarray(dataStart, dataStart + compSize);
                if (compMethod === 0) return new TextDecoder().decode(compData);
                // deflate-raw (method 8)
                const ds = new DecompressionStream('deflate-raw');
                const writer = ds.writable.getWriter();
                writer.write(compData.slice());
                writer.close();
                const reader = ds.readable.getReader();
                const chunks = [];
                for (;;) {
                    const { value, done } = await reader.read();
                    if (done) break;
                    chunks.push(value);
                }
                const total = chunks.reduce((s, c) => s + c.length, 0);
                const out = new Uint8Array(total);
                let off = 0;
                for (const c of chunks) { out.set(c, off); off += c.length; }
                return new TextDecoder().decode(out);
            }
            pos = dataStart + (compSize > 0 ? compSize : 1);
        }
        throw new Error('3D/3dmodel.model not found in 3MF archive');
    }

    // Parse 3MF ZIP bytes and return a multi-material GLB Blob
    async convert3MFtoGLB(zipBytes) {
        const xml = await this.extract3MFXml(zipBytes);
        const doc = new DOMParser().parseFromString(xml, 'text/xml');

        // ── Materials ──────────────────────────────────────────────────────────
        const materials = [];
        for (const base of doc.getElementsByTagName('base')) {
            const hex = (base.getAttribute('displaycolor') || '#CCCCCCFF');
            materials.push({
                r: parseInt(hex.slice(1, 3), 16) / 255,
                g: parseInt(hex.slice(3, 5), 16) / 255,
                b: parseInt(hex.slice(5, 7), 16) / 255,
                a: hex.length >= 9 ? parseInt(hex.slice(7, 9), 16) / 255 : 1.0,
            });
        }
        if (!materials.length) materials.push({ r: 0.75, g: 0.75, b: 0.75, a: 1.0 });

        // ── Vertices ───────────────────────────────────────────────────────────
        const vertEls = doc.getElementsByTagName('vertex');
        const verts = new Float32Array(vertEls.length * 3);
        let vi = 0;
        for (const v of vertEls) {
            verts[vi++] = parseFloat(v.getAttribute('x'));
            verts[vi++] = parseFloat(v.getAttribute('y'));
            verts[vi++] = parseFloat(v.getAttribute('z'));
        }

        // ── Triangles grouped by material index ────────────────────────────────
        const objEl = doc.getElementsByTagName('object')[0];
        const defaultMat = parseInt(objEl?.getAttribute('pindex') || '0');
        const trisByMat = new Map();
        for (const tri of doc.getElementsByTagName('triangle')) {
            const mi = tri.hasAttribute('p1') ? parseInt(tri.getAttribute('p1')) : defaultMat;
            if (!trisByMat.has(mi)) trisByMat.set(mi, []);
            const g = trisByMat.get(mi);
            g.push(parseInt(tri.getAttribute('v1')),
                   parseInt(tri.getAttribute('v2')),
                   parseInt(tri.getAttribute('v3')));
        }

        return this.createMultiMaterialGLB(verts, trisByMat, materials);
    }

    // Build a GLB with one primitive per color group
    createMultiMaterialGLB(verts, trisByMat, materials) {
        // ── Vertex bounds ──────────────────────────────────────────────────────
        let minX = Infinity, minY = Infinity, minZ = Infinity;
        let maxX = -Infinity, maxY = -Infinity, maxZ = -Infinity;
        for (let i = 0; i < verts.length; i += 3) {
            if (verts[i]   < minX) minX = verts[i];   if (verts[i]   > maxX) maxX = verts[i];
            if (verts[i+1] < minY) minY = verts[i+1]; if (verts[i+1] > maxY) maxY = verts[i+1];
            if (verts[i+2] < minZ) minZ = verts[i+2]; if (verts[i+2] > maxZ) maxZ = verts[i+2];
        }

        // ── Pack binary: [vertices] [idx0] [idx1] ... ─────────────────────────
        const matKeys = [...trisByMat.keys()];
        const idxArrays = matKeys.map(k => new Uint32Array(trisByMat.get(k)));
        const idxTotalBytes = idxArrays.reduce((s, a) => s + a.byteLength, 0);
        const binData = new Uint8Array(verts.byteLength + idxTotalBytes);
        binData.set(new Uint8Array(verts.buffer, verts.byteOffset, verts.byteLength), 0);
        const idxOffsets = [];
        let bOff = verts.byteLength;
        for (const arr of idxArrays) {
            idxOffsets.push(bOff);
            binData.set(new Uint8Array(arr.buffer), bOff);
            bOff += arr.byteLength;
        }

        // ── glTF JSON ──────────────────────────────────────────────────────────
        const bufferViews = [
            { buffer: 0, byteOffset: 0, byteLength: verts.byteLength, target: 34962 },
            ...idxArrays.map((arr, i) => ({
                buffer: 0, byteOffset: idxOffsets[i], byteLength: arr.byteLength, target: 34963
            }))
        ];
        const accessors = [
            {
                bufferView: 0, byteOffset: 0, componentType: 5126,
                count: verts.length / 3, type: 'VEC3',
                max: [maxX, maxY, maxZ], min: [minX, minY, minZ]
            },
            ...idxArrays.map((arr, i) => ({
                bufferView: i + 1, byteOffset: 0, componentType: 5125,
                count: arr.length, type: 'SCALAR'
            }))
        ];
        const gltfMaterials = matKeys.map(mi => {
            const m = materials[mi] || { r: 0.75, g: 0.75, b: 0.75, a: 1.0 };
            return {
                pbrMetallicRoughness: {
                    baseColorFactor: [m.r, m.g, m.b, m.a],
                    metallicFactor: 0.0,
                    roughnessFactor: 0.75
                },
                doubleSided: true,
                alphaMode: m.a < 1.0 ? 'BLEND' : 'OPAQUE'
            };
        });
        const primitives = matKeys.map((_, i) => ({
            attributes: { POSITION: 0 }, indices: i + 1, material: i
        }));

        const scene = {
            asset: { version: '2.0', generator: 'Prosthetic Hand AI' },
            scene: 0,
            scenes: [{ nodes: [0] }],
            nodes: [{ mesh: 0 }],
            meshes: [{ primitives }],
            materials: gltfMaterials,
            buffers: [{ byteLength: binData.byteLength }],
            bufferViews,
            accessors
        };

        // ── Pack GLB ───────────────────────────────────────────────────────────
        const jsonBuf = new TextEncoder().encode(JSON.stringify(scene));
        const jsonPad = (4 - (jsonBuf.length % 4)) % 4;
        const binPad  = (4 - (binData.length  % 4)) % 4;
        const totalLen = 12 + 8 + jsonBuf.length + jsonPad + 8 + binData.length + binPad;

        const glb = new ArrayBuffer(totalLen);
        const dv = new DataView(glb);
        let p = 0;
        dv.setUint32(p, 0x46546C67, true); p += 4;   // 'glTF'
        dv.setUint32(p, 2, true); p += 4;
        dv.setUint32(p, totalLen, true); p += 4;
        // JSON chunk
        dv.setUint32(p, jsonBuf.length + jsonPad, true); p += 4;
        dv.setUint32(p, 0x4E4F534A, true); p += 4;   // 'JSON'
        new Uint8Array(glb, p).set(jsonBuf); p += jsonBuf.length;
        new Uint8Array(glb, p).fill(0x20, 0, jsonPad); p += jsonPad;
        // BIN chunk
        dv.setUint32(p, binData.length + binPad, true); p += 4;
        dv.setUint32(p, 0x004E4942, true); p += 4;   // 'BIN\0'
        new Uint8Array(glb, p).set(binData); p += binData.length;
        new Uint8Array(glb, p).fill(0, 0, binPad);

        return new Blob([glb], { type: 'model/gltf-binary' });
    }

    // Parse OFF/COFF and convert to a (possibly multi-material) GLB.
    // When OpenSCAD exports colored geometry it appends per-face RGB integers
    // after the vertex indices: "3 v1 v2 v3 R G B" (values 0–255).
    async convertOFFtoGLB(offText) {
        const lines = offText.split('\n').map(l => l.trim()).filter(l => l && !l.startsWith('#'));

        let currentLine = 0;
        let counts;

        // Handle OFF / COFF header
        if (lines[0].match(/^C?OFF(\s|$)/)) {
            counts = lines[0].replace(/^C?OFF\s*/, '').trim();
            currentLine = 1;
        }
        if (!counts) {
            counts = lines[currentLine++];
        }

        const [numVertices, numFaces] = counts.split(/\s+/).map(Number);
        console.log(`OFF file has ${numVertices} vertices and ${numFaces} faces`);

        // Parse vertices
        const vertices = [];
        for (let i = 0; i < numVertices; i++) {
            const parts = lines[currentLine + i].split(/\s+/).map(Number);
            vertices.push(parts[0], parts[1], parts[2]);
        }
        currentLine += numVertices;

        // Parse faces — COFF appends R G B (0–255) or R G B A after vertex indices
        const trisByColor = new Map();  // "R,G,B,A" → [v0,v1,v2, ...]
        for (let i = 0; i < numFaces; i++) {
            const parts = lines[currentLine + i].split(/\s+/).map(Number);
            const n = parts[0];
            const faceVerts = parts.slice(1, n + 1);

            // Color key from trailing RGBA integers (0–255); default to grey
            let colorKey = 'default';
            if (parts.length > n + 1) {
                const r = parts[n + 1], g = parts[n + 2], b = parts[n + 3];
                const a = parts.length > n + 4 ? parts[n + 4] : 255;
                colorKey = `${r},${g},${b},${a}`;
            }
            if (!trisByColor.has(colorKey)) trisByColor.set(colorKey, []);
            const bucket = trisByColor.get(colorKey);
            for (let j = 1; j < faceVerts.length - 1; j++) {
                bucket.push(faceVerts[0], faceVerts[j], faceVerts[j + 1]);
            }
        }

        console.log(`COFF color groups: ${trisByColor.size}, vertices: ${vertices.length / 3}`);

        // Build materials from color keys
        const matKeys = [...trisByColor.keys()];
        const materials = matKeys.map(k => {
            if (k === 'default') return { r: 0.75, g: 0.75, b: 0.75, a: 1.0 };
            const [r, g, b, a] = k.split(',').map(Number);
            return { r: r/255, g: g/255, b: b/255, a: a/255 };
        });
        const indexMap = new Map(matKeys.map((k, i) => [k, i]));
        const trisByMatIdx = new Map(matKeys.map((k, i) => [i, trisByColor.get(k)]));

        return this.createMultiMaterialGLB(new Float32Array(vertices), trisByMatIdx, materials);
    }

    // Create a minimal single-material GLB (legacy path, unused by preview)
    createSimpleGLB(vertices, indices) {
        // GLB structure: Header + JSON chunk + Binary chunk

        const scene = {
            asset: { version: "2.0", generator: "Prosthetic Hand AI Parameter Generator" },
            scene: 0,
            scenes: [{ nodes: [0] }],
            nodes: [{ mesh: 0 }],
            meshes: [{
                primitives: [{
                    attributes: { POSITION: 0 },
                    indices: 1,
                    material: 0
                }]
            }],
            materials: [{
                pbrMetallicRoughness: {
                    baseColorFactor: [0.2, 0.1, 0.8, 1.0],
                    metallicFactor: 0.0,
                    roughnessFactor: 0.8
                },
                doubleSided: true
            }],
            buffers: [{ byteLength: 0 }],
            bufferViews: [
                { buffer: 0, byteOffset: 0, byteLength: vertices.byteLength, target: 34962 },
                { buffer: 0, byteOffset: vertices.byteLength, byteLength: indices.byteLength, target: 34963 }
            ],
            accessors: [
                {
                    bufferView: 0,
                    byteOffset: 0,
                    componentType: 5126,
                    count: vertices.length / 3,
                    type: "VEC3",
                    max: [Math.max(...vertices.filter((_, i) => i % 3 === 0)),
                          Math.max(...vertices.filter((_, i) => i % 3 === 1)),
                          Math.max(...vertices.filter((_, i) => i % 3 === 2))],
                    min: [Math.min(...vertices.filter((_, i) => i % 3 === 0)),
                          Math.min(...vertices.filter((_, i) => i % 3 === 1)),
                          Math.min(...vertices.filter((_, i) => i % 3 === 2))]
                },
                {
                    bufferView: 1,
                    byteOffset: 0,
                    componentType: 5125,
                    count: indices.length,
                    type: "SCALAR"
                }
            ]
        };

        // Update buffer byte length
        scene.buffers[0].byteLength = vertices.byteLength + indices.byteLength;

        const jsonString = JSON.stringify(scene);
        const jsonBuffer = new TextEncoder().encode(jsonString);

        // Align to 4-byte boundary
        const jsonPadding = (4 - (jsonBuffer.length % 4)) % 4;
        const jsonChunkLength = jsonBuffer.length + jsonPadding;

        const binaryBuffer = new Uint8Array(vertices.byteLength + indices.byteLength);
        binaryBuffer.set(new Uint8Array(vertices.buffer), 0);
        binaryBuffer.set(new Uint8Array(indices.buffer), vertices.byteLength);

        const binaryPadding = (4 - (binaryBuffer.length % 4)) % 4;
        const binaryChunkLength = binaryBuffer.length + binaryPadding;

        // Create GLB file
        const totalLength = 12 + 8 + jsonChunkLength + 8 + binaryChunkLength;
        const glb = new ArrayBuffer(totalLength);
        const view = new DataView(glb);
        let offset = 0;

        // GLB header
        view.setUint32(offset, 0x46546C67, true); offset += 4; // magic: "glTF"
        view.setUint32(offset, 2, true); offset += 4; // version
        view.setUint32(offset, totalLength, true); offset += 4; // length

        // JSON chunk
        view.setUint32(offset, jsonChunkLength, true); offset += 4;
        view.setUint32(offset, 0x4E4F534A, true); offset += 4; // "JSON"
        new Uint8Array(glb, offset, jsonBuffer.length).set(jsonBuffer); offset += jsonBuffer.length;
        for (let i = 0; i < jsonPadding; i++) view.setUint8(offset++, 0x20); // space padding

        // Binary chunk
        view.setUint32(offset, binaryChunkLength, true); offset += 4;
        view.setUint32(offset, 0x004E4942, true); offset += 4; // "BIN\0"
        new Uint8Array(glb, offset, binaryBuffer.length).set(binaryBuffer); offset += binaryBuffer.length;
        for (let i = 0; i < binaryPadding; i++) view.setUint8(offset++, 0);

        return new Blob([glb], { type: 'model/gltf-binary' });
    }

    base64ToArrayBuffer(data) {
        // Check if data is already an ArrayBuffer or Uint8Array
        if (data instanceof ArrayBuffer) {
            return data;
        }
        if (data instanceof Uint8Array) {
            return data.buffer;
        }

        // If it's a string, try to decode as base64
        if (typeof data === 'string') {
            try {
                const binaryString = atob(data);
                const bytes = new Uint8Array(binaryString.length);
                for (let i = 0; i < binaryString.length; i++) {
                    bytes[i] = binaryString.charCodeAt(i);
                }
                return bytes.buffer;
            } catch (e) {
                console.error('Base64 decode error:', e);
                // If base64 decode fails, try treating as raw binary string
                const bytes = new Uint8Array(data.length);
                for (let i = 0; i < data.length; i++) {
                    bytes[i] = data.charCodeAt(i) & 0xff;
                }
                return bytes.buffer;
            }
        }

        // Fallback: return as-is
        return data;
    }

    // Entry point for the Export button. Opens the selection modal so the user can
    // pick part(s) to export and the output format (STL or 3MF). Models without
    // declared `parts` show a single "Whole model" row, pre-checked.
    exportSTL() {
        if (!this.currentModel) {
            this.updateStatus(t('st.noModel'), 'error');
            return;
        }
        this.openExportModal();
    }

    openExportModal() {
        const modal = document.getElementById('export-modal');
        const list = document.getElementById('export-items');
        const status = document.getElementById('export-status');
        if (!modal || !list) {
            this.runExport([{ id: 'combined', name: 'Whole model', combined: true }]);
            return;
        }
        status.textContent = '';

        // A "combined" option plus one row per declared printable part. When the
        // model declares no parts, the combined row is the only choice and starts
        // checked; otherwise combined is unchecked and each part is checked.
        const parts = Array.isArray(this.currentModel.parts) ? this.currentModel.parts : [];
        const items = [
            { id: 'combined', name: 'Whole model (single file)', combined: true, checked: parts.length === 0 },
            ...parts.map(p => ({ id: p.id, name: this.locField(p, 'name') || p.name, material: this.locField(p, 'material'), checked: true })),
        ];
        list.innerHTML = items.map(it => `
            <label class="export-row">
                <input type="checkbox" class="export-item" value="${this.escapeAttr(it.id)}" ${it.checked ? 'checked' : ''}>
                ${this.escapeAttr(it.name)}
            </label>${it.material ? `<span class="export-mat">${this.escapeAttr(t('mat.exportLabel', { m: it.material }))}</span>` : ''}`).join('');

        const checkboxes = () => Array.from(list.querySelectorAll('.export-item'));
        const selectAll = document.getElementById('export-select-all');
        selectAll.checked = checkboxes().every(c => c.checked);
        selectAll.onchange = () => checkboxes().forEach(c => { c.checked = selectAll.checked; });
        list.onchange = () => { selectAll.checked = checkboxes().every(c => c.checked); };

        const close = () => this.closeExportModal();
        document.getElementById('export-close-btn').onclick = close;
        const scadBtn = document.getElementById('export-scad-btn');
        if (scadBtn) scadBtn.onclick = () => this.exportScadSource();
        document.getElementById('export-cancel-btn').onclick = close;
        modal.onclick = (e) => { if (e.target === modal) close(); };

        // STL loses the indexed topology (slicers re-merge coincident points and
        // report non-manifold edges), so 3MF is the default and STL shows a warning.
        const stlWarn = document.getElementById('export-stl-warning');
        const syncFmtWarn = () => {
            const f = document.querySelector('input[name="export-format-opt"]:checked');
            if (stlWarn) stlWarn.hidden = !(f && f.value === 'stl');
        };
        document.querySelectorAll('input[name="export-format-opt"]').forEach(r => { r.onchange = syncFmtWarn; });
        syncFmtWarn();

        document.getElementById('export-confirm-btn').onclick = () => {
            const selected = checkboxes().filter(c => c.checked).map(c => c.value);
            if (!selected.length) { status.textContent = 'Select at least one item.'; return; }
            const modelParts = Array.isArray(this.currentModel.parts) ? this.currentModel.parts : [];
            const selections = selected.map(id => id === 'combined'
                ? { id: 'combined', name: 'Whole model', combined: true }
                : modelParts.find(p => p.id === id));
            const fmtEl = document.querySelector('input[name="export-format-opt"]:checked');
            const format = (fmtEl && fmtEl.value === 'stl') ? 'stl' : '3mf';
            this.closeExportModal();
            this.runExport(selections, format);
        };

        modal.classList.add('active');
    }

    closeExportModal() {
        const modal = document.getElementById('export-modal');
        if (modal) modal.classList.remove('active');
    }

    // Download the model's OpenSCAD source as a ZIP: the main file exactly as it is
    // rendered (the current values written in, and any hand edits in the code editor),
    // every dependency under the name the main file includes it by, and a README with
    // how to open it, the values used and the licence notice. Nothing is rendered.
    async exportScadSource() {
        if (!this.currentModel) return;
        const model = this.currentModel;
        const status = document.getElementById('export-status');
        const btn = document.getElementById('export-scad-btn');
        const enc = new TextEncoder();
        if (btn) btn.disabled = true;
        if (status) status.textContent = t('st.scadPreparing');
        try {
            const mainName = String(model.file || `${model.id}.scad`).split('/').pop();
            const files = [{ name: mainName, data: enc.encode(document.getElementById('editor').value) }];
            for (const dep of this.dependencyFiles || []) {
                const name = String(dep.path || '').replace(/^\/+/, '');
                if (!name || name === mainName || files.some(f => f.name === name)) continue;
                if (typeof dep.content === 'string') {
                    files.push({ name, data: enc.encode(dep.content) });
                } else if (dep.url) {
                    const r = await fetch(dep.url);
                    if (!r.ok) throw new Error(`${name}: HTTP ${r.status}`);
                    files.push({ name, data: new Uint8Array(await r.arrayBuffer()) });
                }
            }
            files.push({ name: 'README.txt', data: enc.encode(this._scadReadme(model, mainName, files.map(f => f.name))) });

            const zipName = `${model.id}_openscad.zip`;
            this._downloadBlob(new Blob([this._zipStore(files)], { type: 'application/zip' }), zipName);
            if (status) status.textContent = '';
            this.updateStatus(t('st.scadExported', { name: zipName }), 'success');
        } catch (error) {
            console.error('OpenSCAD export error:', error);
            if (status) status.textContent = t('st.scadExportError', { msg: error.message });
        } finally {
            if (btn) btn.disabled = false;
        }
    }

    // README.txt for the OpenSCAD download, in the UI language.
    _scadReadme(model, mainName, fileNames) {
        const name = this.locField(model, 'name') || model.id;
        const values = (model.parameters || [])
            .filter(p => Object.prototype.hasOwnProperty.call(this.parameters, p.name))
            .map(p => `  ${p.name} = ${JSON.stringify(this.parameters[p.name])}`);
        const links = (Array.isArray(model.links) ? model.links : [])
            .filter(l => l && /^https?:\/\//i.test(l.url || ''))
            .map(l => `  ${this.locField(l, 'label') || l.url}: ${l.url}`);
        return [
            name,
            '='.repeat(name.length),
            t('readme.generated', { date: new Date().toISOString().slice(0, 10) }),
            '',
            t('readme.how', { main: mainName }),
            '',
            t('readme.files'),
            ...fileNames.map(f => `  ${f}`),
            '',
            t('readme.values', { main: mainName }),
            ...values,
            '',
            t('readme.edited'),
            '',
            t('readme.license'),
            ...(links.length ? ['', t('readme.links'), ...links] : []),
            '',
        ].join('\n');
    }

    // Render and download one file (3MF by default, or STL) per selection. A single selection downloads
    // directly; multiple selections are bundled into a ZIP.
    async runExport(selections, format = '3mf') {
        if (!this.currentModel) return;
        const baseCode = document.getElementById('editor').value;
        this.showLoading(true);

        // Switch assembled-view models into their flat print-bed layout so every
        // exported part sits flat for slicing instead of floating in assembled pose.
        const exportCode = this._applyExportLayout(baseCode);

        // The render/bed-seat/merge pipeline always produces binary STL internally;
        // for 3MF we convert that positioned mesh at the packaging step. 3MF embeds
        // explicit millimetre units, so slicers import at the correct scale.
        const is3mf = format === '3mf';
        const ext = is3mf ? '3mf' : 'stl';
        const mime = is3mf ? 'model/3mf' : 'model/stl';

        try {
            const files = [];
            for (let i = 0; i < selections.length; i++) {
                const sel = selections[i];
                this.updateStatus(t('st.exporting', { name: sel.name, i: i + 1, n: selections.length }), '');
                let data;
                if (is3mf) {
                    // 3MF renders in colored OFF so the model's color() choices carry
                    // through as 3MF materials (multi-material print-ready).
                    const mesh = await this._renderColoredSelection(sel, exportCode);
                    data = this._coloredMeshToThreeMF(mesh);
                } else {
                    data = await this._renderSelection(sel, exportCode);
                }
                files.push({ name: `${this.currentModel.id}_${sel.id}.${ext}`, data });
            }

            if (files.length === 1) {
                this._downloadBlob(new Blob([files[0].data], { type: mime }), files[0].name);
            } else {
                const zip = this._zipStore(files);
                this._downloadBlob(new Blob([zip], { type: 'application/zip' }),
                    `${this.currentModel.id}_parts_${Date.now()}.zip`);
            }
            this.updateStatus(t(files.length > 1 ? 'st.exportedMany' : 'st.exportedOne', { n: files.length, fmt: ext.toUpperCase() }), 'success');
        } catch (error) {
            this.updateStatus(t('st.exportError', { msg: error.message }), 'error');
            console.error('Export error:', error);
        } finally {
            this.showLoading(false);
        }
    }

    // Render one export selection to a bed-seated binary STL.
    //
    // For the "Whole model" selection on a model that declares printable parts, we
    // render each part on its own, drop each to the bed, and merge the meshes into
    // one plate. This guarantees every part sits co-planar on Z=0 regardless of how
    // its model authors that part's height — far more robust than seating the whole
    // assembly in one pass, where parts authored at different heights would float.
    async _renderSelection(sel, exportCode) {
        const parts = (this.currentModel && this.currentModel.parts) || [];
        if (sel.combined && parts.length) {
            const datas = [];
            for (const p of parts) {
                datas.push(this._dropStlToBed(await this._renderStlFromCode(this._buildPartCode(exportCode, p))));
            }
            return this._mergeBinaryStl(datas);
        }
        const code = sel.combined ? exportCode : this._buildPartCode(exportCode, sel);
        return this._dropStlToBed(await this._renderStlFromCode(code));
    }

    // Concatenate several binary-STL meshes into one. Triangle payloads are copied
    // verbatim (positions already absolute), so parts keep their laid-out X/Y tile
    // positions and individually-seated Z. Empty/oversized inputs are skipped.
    _mergeBinaryStl(datas) {
        const valid = datas.filter(d => d instanceof Uint8Array && d.length >= 84
            && 84 + new DataView(d.buffer, d.byteOffset, d.byteLength).getUint32(80, true) * 50 <= d.length);
        if (valid.length <= 1) return valid[0] || new Uint8Array(84);
        const triCount = d => new DataView(d.buffer, d.byteOffset, d.byteLength).getUint32(80, true);
        const total = valid.reduce((sum, d) => sum + triCount(d), 0);
        const out = new Uint8Array(84 + total * 50);
        new DataView(out.buffer).setUint32(80, total, true);
        let off = 84;
        for (const d of valid) {
            const bytes = triCount(d) * 50;
            out.set(d.subarray(84, 84 + bytes), off);
            off += bytes;
        }
        return out;
    }

    // Append the model's declared export-layout overrides (e.g. `print_layout =
    // true;`) so assembled-view models export their flat print-bed layout. Models
    // without an `exportLayout` map are returned unchanged.
    _applyExportLayout(baseCode) {
        const overrides = this.currentModel && this.currentModel.exportLayout;
        if (!overrides || typeof overrides !== 'object') return baseCode;
        const lines = Object.entries(overrides).map(([k, v]) => `${k} = ${JSON.stringify(v)};`);
        if (!lines.length) return baseCode;
        return `${baseCode}\n\n// -- export print-layout override --\n${lines.join('\n')}\n`;
    }

    // Append overrides that isolate a single part: enable this part's toggles and
    // disable every other part's toggles. OpenSCAD honours the last assignment.
    _buildPartCode(baseCode, part) {
        const allToggles = new Set();
        for (const p of this.currentModel.parts) (p.toggles || []).forEach(t => allToggles.add(t));
        const on = new Set(part.toggles || []);
        const lines = Array.from(allToggles).map(t => `${t} = ${on.has(t) ? 'true' : 'false'};`);
        return `${baseCode}\n\n// -- per-part export override (${part.id}) --\n${lines.join('\n')}\n`;
    }

    // Translate a binary-STL mesh in place so its lowest vertex rests on Z=0 (the
    // print bed). Models author parts in their own coordinate frame — assembled
    // poses, wrist-pin datums — so an exported part can float above or sink below
    // the bed. Seating every part on Z=0 makes each STL drop-in printable and keeps
    // the tiled whole-model plate flat. A no-op for parts already on the bed.
    _dropStlToBed(data) {
        if (!(data instanceof Uint8Array) || data.length < 84) return data;
        const dv = new DataView(data.buffer, data.byteOffset, data.byteLength);
        const triCount = dv.getUint32(80, true);
        if (84 + triCount * 50 > data.length) return data; // not the binary STL we expect
        let minZ = Infinity;
        for (let t = 0; t < triCount; t++) {
            const base = 84 + t * 50;
            for (let v = 0; v < 3; v++) {
                const z = dv.getFloat32(base + 12 + v * 12 + 8, true);
                if (z < minZ) minZ = z;
            }
        }
        if (!isFinite(minZ) || Math.abs(minZ) < 1e-6) return data;
        for (let t = 0; t < triCount; t++) {
            const base = 84 + t * 50;
            for (let v = 0; v < 3; v++) {
                const off = base + 12 + v * 12 + 8;
                dv.setFloat32(off, dv.getFloat32(off, true) - minZ, true);
            }
        }
        return data;
    }

    // Render SCAD source through a one-shot worker to `outPath` in the given export
    // format, resolving the raw output Uint8Array. Shared by the STL and colored-OFF
    // export renderers.
    _runExportWorker(code, outPath, format) {
        return new Promise((resolve, reject) => {
            const worker = new Worker('openscad-worker.js');
            const timeout = setTimeout(() => { worker.terminate(); reject(new Error('Export timeout')); }, 120000);

            const backendFlag = (this.currentModel && this.currentModel.renderBackend !== undefined)
                ? this.currentModel.renderBackend : 'manifold';
            const backendArgs = backendFlag ? ['--backend', backendFlag] : [];
            const useArchiveLibraries = !!(this.currentModel && this.currentModel.mountArchives);

            worker.onmessage = (e) => {
                if (!e.data.result) return;
                clearTimeout(timeout);
                const result = e.data.result;
                worker.terminate();
                if (result.outputs && result.outputs.length > 0) {
                    resolve(result.outputs[0][1]); // Uint8Array, NOT base64
                } else {
                    const errMsg = this._scadAssertMessage(result) || result.error || (result.mergedOutputs || [])
                        .filter(m => m.stderr || m.error).map(m => m.stderr || m.error).join(' ')
                        || 'No output generated';
                    reject(new Error(String(errMsg).substring(0, 300)));
                }
            };
            worker.onerror = (err) => { clearTimeout(timeout); worker.terminate(); reject(err); };

            worker.postMessage({
                inputs: [{ path: '/input.scad', content: code }, ...(this.dependencyFiles || [])],
                args: ['/input.scad', '-o', outPath, '--export-format', format, ...backendArgs],
                outputPaths: [outPath],
                mountArchives: useArchiveLibraries,
            });
        });
    }

    // Render SCAD source to a binary-STL Uint8Array.
    _renderStlFromCode(code) {
        return this._runExportWorker(code, '/output.stl', 'binstl');
    }

    // Render SCAD source to colored OFF (COFF) text, preserving per-face color() data.
    async _renderOffFromCode(code) {
        const bytes = await this._runExportWorker(code, '/output.off', 'off');
        return new TextDecoder().decode(bytes);
    }

    _downloadBlob(blob, filename) {
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = filename;
        document.body.appendChild(a);
        a.click();
        document.body.removeChild(a);
        URL.revokeObjectURL(url);
    }

    // Render one export selection to a seated, colored mesh: shared vertices plus
    // triangles bucketed by color. Mirrors _renderSelection but in colored OFF, so the
    // per-face colors from the model's color() calls survive into 3MF. For a whole-
    // model selection with printable parts, each part is rendered, seated on the bed,
    // and merged — matching the STL path so every part sits coplanar on Z=0.
    async _renderColoredSelection(sel, exportCode) {
        const parts = (this.currentModel && this.currentModel.parts) || [];
        const acc = { verts: [], groups: new Map(), labels: [] }; // groups: "#RRGGBB" → [i,j,k,...]
        // labels: [{ from: firstVertexIndex, label }] — the part each vertex range came
        // from, used to name the separate bodies in the exported 3MF.
        const addMesh = (mesh, label) => {
            const base = acc.verts.length / 3;
            acc.labels.push({ from: base, label });
            for (const c of mesh.verts) acc.verts.push(c);
            for (const [hex, tris] of mesh.groups) {
                let g = acc.groups.get(hex);
                if (!g) { g = []; acc.groups.set(hex, g); }
                for (const idx of tris) g.push(idx + base);
            }
        };
        if (sel.combined && parts.length) {
            for (const p of parts) {
                const off = await this._renderOffFromCode(this._buildPartCode(exportCode, p));
                addMesh(this._seatColoredMesh(this._parseColoredOff(off)), p.id);
            }
        } else {
            const code = sel.combined ? exportCode : this._buildPartCode(exportCode, sel);
            const label = sel.combined ? (this.currentModel && this.currentModel.id) || 'model' : sel.id;
            addMesh(this._seatColoredMesh(this._parseColoredOff(await this._renderOffFromCode(code))), label);
        }
        return acc;
    }

    // Parse colored OFF (COFF): shared vertices, then faces whose trailing R G B[ A]
    // integers (0–255) give the color. Returns flat vertex coords plus triangles
    // bucketed by "#RRGGBB"; faces with no color fall back to a neutral grey.
    _parseColoredOff(offText) {
        const lines = offText.split('\n').map(l => l.trim()).filter(l => l && !l.startsWith('#'));
        let cur = 0, counts;
        if (lines[0] && lines[0].match(/^C?OFF(\s|$)/)) { counts = lines[0].replace(/^C?OFF\s*/, '').trim(); cur = 1; }
        if (!counts) counts = lines[cur++];
        const [numV, numF] = counts.split(/\s+/).map(Number);

        const verts = [];
        for (let i = 0; i < numV; i++) {
            const p = lines[cur + i].split(/\s+/).map(Number);
            verts.push(p[0], p[1], p[2]);
        }
        cur += numV;

        const groups = new Map();
        for (let i = 0; i < numF; i++) {
            const p = lines[cur + i].split(/\s+/).map(Number);
            const n = p[0];
            const fv = p.slice(1, n + 1);
            const hex = (p.length > n + 3) ? this._rgbToHex(p[n + 1], p[n + 2], p[n + 3]) : '#CCCCCC';
            let bucket = groups.get(hex);
            if (!bucket) { bucket = []; groups.set(hex, bucket); }
            for (let j = 1; j < fv.length - 1; j++) bucket.push(fv[0], fv[j], fv[j + 1]); // fan-triangulate
        }
        return { verts, groups };
    }

    // Translate a parsed mesh so its lowest vertex rests on Z=0 (the print bed), the
    // colored-path counterpart of _dropStlToBed.
    _seatColoredMesh(mesh) {
        let minZ = Infinity;
        for (let i = 2; i < mesh.verts.length; i += 3) if (mesh.verts[i] < minZ) minZ = mesh.verts[i];
        if (isFinite(minZ) && Math.abs(minZ) > 1e-6) {
            for (let i = 2; i < mesh.verts.length; i += 3) mesh.verts[i] -= minZ;
        }
        return mesh;
    }

    _rgbToHex(r, g, b) {
        const h = (n) => Math.max(0, Math.min(255, Math.round(n))).toString(16).padStart(2, '0');
        return ('#' + h(r) + h(g) + h(b)).toUpperCase();
    }

    // Serialize a seated colored mesh to a 3MF (OPC ZIP) package. Distinct colors form
    // a <basematerials> palette and every triangle carries a p1 index into it — the
    // core-spec mechanism a multi-material slicer reads to assign a filament per color.
    // 3MF also records explicit millimetre units, so slicers import at the right scale.
    // (This is the same shape the app's own convert3MFtoGLB reader round-trips.)
    _coloredMeshToThreeMF(acc) {
        const colors = [...acc.groups.keys()];
        if (!colors.length || !acc.verts.length) throw new Error('Nothing to export (empty mesh)');

        // Flatten triangles with their material index.
        const tris = []; // [a, b, c, materialIndex]
        colors.forEach((hex, ci) => {
            const t = acc.groups.get(hex);
            for (let i = 0; i < t.length; i += 3) tris.push([t[i], t[i + 1], t[i + 2], ci]);
        });

        const bodies = this._splitBodies(acc.verts, tris, acc.labels || []);
        const bases = colors.map((hex, ci) => `<base name="c${ci}" displaycolor="${hex}FF"/>`).join('');
        const objXml = [], itemXml = [];
        bodies.forEach((body, k) => {
            const id = k + 2; // id 1 is the material palette
            const remap = new Map(), vXml = [], tXml = [];
            const vid = (v) => {
                let n = remap.get(v);
                if (n === undefined) {
                    n = remap.size; remap.set(v, n);
                    vXml.push(`<vertex x="${this._fmtCoord(acc.verts[3 * v])}" y="${this._fmtCoord(acc.verts[3 * v + 1])}" z="${this._fmtCoord(acc.verts[3 * v + 2])}"/>`);
                }
                return n;
            };
            for (const ti of body.tris) {
                const [a, b, c, ci] = tris[ti];
                tXml.push(`<triangle v1="${vid(a)}" v2="${vid(b)}" v3="${vid(c)}" p1="${ci}"/>`);
            }
            objXml.push(`<object id="${id}" name="${this._xmlEscape(body.name)}" type="model" pid="1" pindex="0"><mesh>`
                + `<vertices>${vXml.join('')}</vertices><triangles>${tXml.join('')}</triangles></mesh></object>`);
            itemXml.push(`<item objectid="${id}"/>`);
        });

        const model = `<?xml version="1.0" encoding="UTF-8"?>\n`
            + `<model unit="millimeter" xml:lang="en-US" xmlns="http://schemas.microsoft.com/3dmanufacturing/core/2015/02">`
            + `<metadata name="Application">Hand Fab</metadata>`
            + `<resources><basematerials id="1">${bases}</basematerials>${objXml.join('')}</resources>`
            + `<build>${itemXml.join('')}</build></model>`;
        const contentTypes = `<?xml version="1.0" encoding="UTF-8"?>\n`
            + `<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">`
            + `<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>`
            + `<Default Extension="model" ContentType="application/vnd.ms-package.3dmanufacturing-3dmodel+xml"/>`
            + `</Types>`;
        const rels = `<?xml version="1.0" encoding="UTF-8"?>\n`
            + `<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">`
            + `<Relationship Target="/3D/3dmodel.model" Id="rel0" Type="http://schemas.microsoft.com/3dmanufacturing/2013/01/3dmodel"/>`
            + `</Relationships>`;

        const enc = new TextEncoder();
        return this._zipStore([
            { name: '[Content_Types].xml', data: enc.encode(contentTypes) },
            { name: '_rels/.rels', data: enc.encode(rels) },
            { name: '3D/3dmodel.model', data: enc.encode(model) },
        ]);
    }

    // Split an indexed triangle mesh into its physical bodies (shells joined by shared
    // vertex indices or touching at a shared vertex position), so each
    // finger segment, pin, washer… is its own 3MF object a slicer can move or rotate.
    // Tiny shells (near-zero volume leftovers) join the nearest real body instead of
    // becoming loose objects. Bodies are named after the part they came from.
    _splitBodies(verts, tris, labels) {
        const nV = verts.length / 3, parent = new Int32Array(nV);
        for (let i = 0; i < nV; i++) parent[i] = i;
        const find = (x) => { while (parent[x] !== x) { parent[x] = parent[parent[x]]; x = parent[x]; } return x; };
        const unite = (x, y) => { const rx = find(x), ry = find(y); if (rx !== ry) parent[ry] = rx; };
        for (const [a, b, c] of tris) { unite(a, b); unite(a, c); }
        // Shells that share a vertex position touch and print as one piece, so they
        // stay in the same object (the mesh keeps its distinct indices — manifold).
        const byPos = new Map();
        for (let v = 0; v < nV; v++) {
            const key = `${verts[3 * v].toFixed(4)},${verts[3 * v + 1].toFixed(4)},${verts[3 * v + 2].toFixed(4)}`;
            const w = byPos.get(key);
            if (w === undefined) byPos.set(key, v); else unite(w, v);
        }
        const comps = new Map();
        tris.forEach((t, ti) => {
            const r = find(t[0]);
            let c = comps.get(r);
            if (!c) { c = { tris: [], vol: 0, lo: [Infinity, Infinity, Infinity], hi: [-Infinity, -Infinity, -Infinity], first: t[0] }; comps.set(r, c); }
            c.tris.push(ti);
            const P = [t[0], t[1], t[2]].map(v => [verts[3 * v], verts[3 * v + 1], verts[3 * v + 2]]);
            c.vol += (P[0][0] * (P[1][1] * P[2][2] - P[1][2] * P[2][1])
                    - P[0][1] * (P[1][0] * P[2][2] - P[1][2] * P[2][0])
                    + P[0][2] * (P[1][0] * P[2][1] - P[1][1] * P[2][0])) / 6;
            for (const p of P) for (let k = 0; k < 3; k++) { c.lo[k] = Math.min(c.lo[k], p[k]); c.hi[k] = Math.max(c.hi[k], p[k]); }
        });
        let list = [...comps.values()];
        list.forEach(c => { c.vol = Math.abs(c.vol); });
        const vmax = Math.max(...list.map(c => c.vol));
        const cut = Math.min(50, 0.02 * vmax); // mm³
        const big = list.filter(c => c.vol >= cut), small = list.filter(c => c.vol < cut);
        if (!big.length) return [{ name: (labels[0] && labels[0].label) || 'model', tris: tris.map((_, i) => i) }];
        for (const f of small) {
            const cen = f.lo.map((v, k) => (v + f.hi[k]) / 2);
            let best = big[0], bd = Infinity;
            for (const b of big) {
                const d = Math.hypot(...[0, 1, 2].map(k => Math.max(0, b.lo[k] - cen[k], cen[k] - b.hi[k])));
                if (d < bd) { bd = d; best = b; }
            }
            best.tris.push(...f.tris);
        }
        const labelOf = (v) => { let l = 'model'; for (const e of labels) { if (e.from <= v) l = e.label; else break; } return l; };
        big.forEach(b => { b.label = labelOf(b.first); b.cx = (b.lo[0] + b.hi[0]) / 2; b.cy = (b.lo[1] + b.hi[1]) / 2; });
        big.sort((a, b) => (a.label < b.label ? -1 : a.label > b.label ? 1 : (a.cx - b.cx) || (a.cy - b.cy)));
        const perLabel = new Map();
        big.forEach(b => perLabel.set(b.label, (perLabel.get(b.label) || 0) + 1));
        const seen = new Map();
        return big.map(b => {
            const n = (seen.get(b.label) || 0) + 1; seen.set(b.label, n);
            return { name: perLabel.get(b.label) > 1 ? `${b.label}_${String(n).padStart(2, '0')}` : b.label, tris: b.tris };
        });
    }

    _xmlEscape(s) {
        return String(s).replace(/[&<>"']/g, ch => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&apos;' }[ch]));
    }

    // Format a coordinate for 3MF XML: fixed 4-decimal (0.1 µm) precision, trailing
    // zeros stripped. Ample for mm-scale printing and keeps the file compact.
    _fmtCoord(n) {
        return String(+n.toFixed(4));
    }

    // Minimal store-only (uncompressed) ZIP writer — bundles STLs without a
    // third-party dependency.
    _zipStore(files) {
        const enc = new TextEncoder();
        const chunks = [];
        const central = [];
        let offset = 0;

        const u16 = (v) => new Uint8Array([v & 0xff, (v >> 8) & 0xff]);
        const u32 = (v) => new Uint8Array([v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >>> 24) & 0xff]);
        const push = (arr) => { chunks.push(arr); offset += arr.length; };

        for (const f of files) {
            const nameBytes = enc.encode(f.name);
            const data = f.data;
            const crc = this._crc32(data);
            const localOffset = offset;

            // Local file header
            push(u32(0x04034b50));
            push(u16(20)); push(u16(0)); push(u16(0));        // version, flags, method (store)
            push(u16(0)); push(u16(0));                       // mod time, date
            push(u32(crc)); push(u32(data.length)); push(u32(data.length));
            push(u16(nameBytes.length)); push(u16(0));        // name len, extra len
            push(nameBytes);
            push(data);

            // Central directory record (written after all files)
            const c = [];
            const cp = (a) => c.push(a);
            cp(u32(0x02014b50));
            cp(u16(20)); cp(u16(20)); cp(u16(0)); cp(u16(0)); // ver made, ver needed, flags, method
            cp(u16(0)); cp(u16(0));                           // time, date
            cp(u32(crc)); cp(u32(data.length)); cp(u32(data.length));
            cp(u16(nameBytes.length)); cp(u16(0)); cp(u16(0)); // name, extra, comment len
            cp(u16(0)); cp(u16(0)); cp(u32(0));               // disk#, int attrs, ext attrs
            cp(u32(localOffset));
            cp(nameBytes);
            central.push(c);
        }

        const cdStart = offset;
        for (const c of central) for (const a of c) push(a);
        const cdSize = offset - cdStart;

        // End of central directory
        push(u32(0x06054b50));
        push(u16(0)); push(u16(0));
        push(u16(files.length)); push(u16(files.length));
        push(u32(cdSize)); push(u32(cdStart));
        push(u16(0));

        const total = chunks.reduce((n, a) => n + a.length, 0);
        const out = new Uint8Array(total);
        let pos = 0;
        for (const a of chunks) { out.set(a, pos); pos += a.length; }
        return out;
    }

    _crc32(buf) {
        let table = this._crcTable;
        if (!table) {
            table = new Uint32Array(256);
            for (let n = 0; n < 256; n++) {
                let c = n;
                for (let k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
                table[n] = c >>> 0;
            }
            this._crcTable = table;
        }
        let crc = 0xffffffff;
        for (let i = 0; i < buf.length; i++) crc = (crc >>> 8) ^ table[(crc ^ buf[i]) & 0xff];
        return (crc ^ 0xffffffff) >>> 0;
    }

    showLoading(show) {
        const loading = document.getElementById('loading');
        if (show) {
            loading.classList.add('active');
        } else {
            loading.classList.remove('active');
        }
    }

    updateStatus(message, type = '') {
        if (type === 'error') this.lastRenderError = String(message || '');
        else if (type === 'success') this.lastRenderError = '';
        const statusDiv = document.getElementById('status');
        statusDiv.textContent = message;
        statusDiv.className = 'status';

        if (type) {
            statusDiv.classList.add(type);
        }

        // Clear success/error messages after 3 seconds
        if (type === 'success' || type === 'error') {
            setTimeout(() => {
                if (statusDiv.textContent === message) {
                    statusDiv.textContent = t('cfg.ready');
                    statusDiv.className = 'status';
                }
            }, 3000);
        }
    }

    async getAISuggestions() {
        if (!this.currentModel) {
            this.updateStatus(t('st.noModel'), 'error');
            return;
        }

        if (!Auth.isAuthenticated()) {
            this.updateStatus(t('st.aiLogin'), 'error');
            return;
        }

        const anthropometricInput = document.getElementById('anthropometric-input').value.trim();
        const apiProvider = document.getElementById('ai-provider').value;

        if (!anthropometricInput) {
            this.updateStatus(t('st.aiNoData'), 'error');
            return;
        }

        this.showLoading(true);
        this.updateStatus(t('st.aiGetting'), '');

        try {
            // Laterality (left/right) is the user's UI choice — never the AI's to infer.
            // Exclude role:"laterality" params from what the AI may set, and state the
            // side the user already picked so the output stays consistent. Generic by
            // design: applies to any paired limb (hand, arm, foot, leg), not just hands.
            // Colour params are cosmetic and user-owned, so keep them out of the AI list too.
            const lateralityParams = this.currentModel.parameters.filter(p => p.role === 'laterality');
            // role:"variant" (e.g. the limb level the device is built for) is likewise chosen by
            // the user before asking; the AI is told the choice and may not change it.
            const variantParams = this.currentModel.parameters.filter(p => p.role === 'variant');
            const aiParams = this.currentModel.parameters.filter(p => p.role !== 'laterality' && p.role !== 'variant' && p.type !== 'color');
            const variantNote = variantParams.map(p => {
                const opt = (p.options || []).find(o => String(o.value) === String(this.parameters[p.name]));
                return `\n- ${p.label || this.formatParamName(p.name)} has already been chosen by the user in the UI: "${opt ? opt.label : this.parameters[p.name]}"${p.caption ? ` (${p.caption})` : ''}. Treat it as fixed and size the device for this variant — do NOT include ${p.name} in your output.`;
            }).join('');
            const sideLabel = (p) => {
                const v = this.parameters[p.name];
                if (typeof v === 'boolean') return v ? 'right' : 'left';
                return String(v).toLowerCase().includes('right') ? 'right' : 'left';
            };
            const sideNote = lateralityParams.length
                ? `\n- Limb side (left/right) has already been chosen by the user in the UI: ${[...new Set(lateralityParams.map(sideLabel))].join(', ')} side. Treat it as fixed — do NOT include ${lateralityParams.map(p => p.name).join(' or ')} in your output, and do not change the side.`
                : '';
            const limbNoun = this.currentModel.limb ? `${this.currentModel.limb} ` : '';
            const promptText = `You are sizing a 3D-printed parametric prosthetic ${limbNoun}model ("${this.currentModel.name}") for the person who will use it (the user — not necessarily a patient).

Anthropometric data of the user:
${anthropometricInput}

These are the model's adjustable parameters. Each has a name, a caption describing what it controls, an allowed range (min/max where applicable), and the current value:
${JSON.stringify(aiParams.map(p => ({
    name: p.name,
    caption: p.caption,
    type: p.type,
    min: p.min,
    max: p.max,
    current: this.parameters[p.name]
})), null, 2)}

Guidance:
- Anthropometric parameters are anatomical measurements in millimetres; use the user's data to set them directly, guided by each parameter's caption above.
- If the data is qualitative (e.g. "woman, 172cm, slim build"), estimate plausible measurements from population norms; women typically run smaller than men, and children smaller than adults.${this.currentModel.aiGuidance ? '\n- ' + this.currentModel.aiGuidance : ''}
- Keep proportions anatomically realistic relative to each other.
- Only suggest values for parameters listed above, by their exact name, and stay within each parameter's min/max.
- Leave hardware/visibility/color parameters at their current values unless the user's data clearly implies a change.${sideNote}${variantNote}

Respond with ONLY a valid JSON object mapping parameter names to suggested values. No prose, no markdown.`;

            const res = await Auth.fetchWithAuth('/api/ai/suggest', {
                method: 'POST',
                body: JSON.stringify({
                    provider: apiProvider,
                    prompt: promptText,
                    // Let the server anchor on the closest population profile.
                    patient_text: anthropometricInput,
                    model_id: this.currentModel.id,
                }),
            });

            const data = await res.json();
            if (!res.ok) throw new Error(data.error || 'AI request failed');

            const aiResponse = data.text;

            // Parse AI response - handle both plain JSON and markdown code blocks
            let suggestions;
            try {
                const jsonMatch = aiResponse.match(/```(?:json)?\s*(\{[\s\S]*?\})\s*```/);
                if (jsonMatch) {
                    suggestions = JSON.parse(jsonMatch[1]);
                } else {
                    suggestions = JSON.parse(aiResponse);
                }
            } catch (e) {
                console.error('Failed to parse AI response:', aiResponse);
                throw new Error('AI response was not valid JSON. Please try again.');
            }

            // Show the Parameters tab, so the suggested values are in view for refinement
            // (the suggestion is a starting point, not a final fit).
            this.showConfigTab('params');
            this.hideBaselineReport();   // the AI values replace what a baseline set

            // Wait for the render, so the loading overlay stays up until the resized model
            // is shown and the status ends with the render result rather than hiding it.
            await this.applySuggestions(suggestions);

        } catch (error) {
            console.error('AI suggestion error:', error);
            this.updateStatus(t('st.aiError', { msg: error.message }), 'error');
        } finally {
            this.showLoading(false);
        }
    }

    // Activate a tab of the configuration card (ai, params, colors, saved) through its
    // button, so the tab's own click handlers in index.html run as for a user click.
    showConfigTab(tab) {
        const btn = document.querySelector(`.hf-config-card .hf-tab-btn[data-tab="${tab}"]`);
        if (btn && !btn.classList.contains('active')) btn.click();
    }

    // ── Saved Configurations ──────────────────────────────────────────────

    setupConfigPanel() {
        const loadBtn = document.getElementById('config-load-btn');
        const saveBtn = document.getElementById('config-save-btn');
        const deleteBtn = document.getElementById('config-delete-btn');

        if (loadBtn) loadBtn.addEventListener('click', () => this.loadSelectedConfig());
        if (saveBtn) saveBtn.addEventListener('click', () => this.saveCurrentConfig());
        if (deleteBtn) deleteBtn.addEventListener('click', () => this.deleteSelectedConfig());
    }

    async loadConfigList() {
        if (!Auth.isAuthenticated()) return;
        const modelFilter = this.currentModel ? `?model_id=${encodeURIComponent(this.currentModel.id)}` : '';
        try {
            const res = await Auth.fetchWithAuth(`/api/configurations${modelFilter}`);
            if (!res.ok) return;
            const configs = await res.json();
            this._configList = configs;

            const select = document.getElementById('saved-config-select');
            if (!select) return;
            select.innerHTML = '<option value="">-- Select saved config --</option>';
            configs.forEach(c => {
                const opt = document.createElement('option');
                opt.value = c.id;
                const owner = c.username !== Auth.getUser()?.username ? ` (${c.username})` : '';
                opt.textContent = `${c.name}${owner}`;
                select.appendChild(opt);
            });
        } catch (err) {
            console.error('Failed to load config list:', err);
        }
    }

    async loadSelectedConfig() {
        const select = document.getElementById('saved-config-select');
        const id = select?.value;
        if (!id) { this.updateStatus(t('st.cfgSelectLoad'), 'error'); return; }

        try {
            const res = await Auth.fetchWithAuth(`/api/configurations/${id}`);
            const config = await res.json();
            if (!res.ok) throw new Error(config.error || 'Load failed');

            // Switch to the right model if needed
            if (!this.currentModel || this.currentModel.id !== config.model_id) {
                const modelSelect = document.getElementById('model-select');
                if (modelSelect) modelSelect.value = config.model_id;
                await this.loadModel(config.model_id);
            }

            this.applySuggestions(config.parameters);

            // Populate name/notes fields
            const nameEl = document.getElementById('config-name');
            const notesEl = document.getElementById('config-notes');
            if (nameEl) nameEl.value = config.name;
            if (notesEl) notesEl.value = config.notes || '';

            this._currentConfigId = config.id;
            this.updateStatus(t('st.cfgLoaded', { name: config.name }), 'success');
        } catch (err) {
            this.updateStatus(t('st.configLoadError', { msg: err.message }), 'error');
        }
    }

    async saveCurrentConfig() {
        if (!this.currentModel) { this.updateStatus(t('st.selectModelFirst'), 'error'); return; }
        if (!Auth.isAuthenticated()) { this.updateStatus(t('st.saveLogin'), 'error'); return; }

        const nameEl = document.getElementById('config-name');
        const notesEl = document.getElementById('config-notes');
        const name = nameEl?.value.trim();
        const notes = notesEl?.value.trim() || '';

        if (!name) { this.updateStatus(t('st.cfgNeedName'), 'error'); return; }

        const body = {
            model_id: this.currentModel.id,
            name,
            parameters: { ...this.parameters },
            notes,
        };

        try {
            // If we have a current config selected and name matches, update; otherwise create new
            const select = document.getElementById('saved-config-select');
            const selectedId = select?.value;
            const currentConfig = this._configList?.find(c => String(c.id) === selectedId);
            const shouldUpdate = currentConfig && currentConfig.name === name;

            let res;
            if (shouldUpdate) {
                res = await Auth.fetchWithAuth(`/api/configurations/${currentConfig.id}`, {
                    method: 'PATCH',
                    body: JSON.stringify({ parameters: body.parameters, notes: body.notes }),
                });
            } else {
                res = await Auth.fetchWithAuth('/api/configurations', {
                    method: 'POST',
                    body: JSON.stringify(body),
                });
            }

            const data = await res.json();
            if (!res.ok) throw new Error(data.error || 'Save failed');

            await this.loadConfigList();

            // Select the saved config
            if (select) select.value = data.id;
            this._currentConfigId = data.id;

            this.updateStatus(t('st.cfgSaved', { name }), 'success');
        } catch (err) {
            this.updateStatus(t('st.cfgSaveError', { msg: err.message }), 'error');
        }
    }

    async deleteSelectedConfig() {
        const select = document.getElementById('saved-config-select');
        const id = select?.value;
        if (!id) { this.updateStatus(t('st.cfgSelectDelete'), 'error'); return; }

        if (!confirm('Delete this saved configuration?')) return;

        try {
            const res = await Auth.fetchWithAuth(`/api/configurations/${id}`, { method: 'DELETE' });
            const data = await res.json();
            if (!res.ok) throw new Error(data.error || 'Delete failed');

            this._currentConfigId = null;
            const nameEl = document.getElementById('config-name');
            const notesEl = document.getElementById('config-notes');
            if (nameEl) nameEl.value = '';
            if (notesEl) notesEl.value = '';

            await this.loadConfigList();
            this.updateStatus(t('st.cfgDeleted'), 'success');
        } catch (err) {
            this.updateStatus(t('st.cfgDeleteError', { msg: err.message }), 'error');
        }
    }

    // note: passed on to renderPreview() to lead the status line after the render.
    applySuggestions(suggestions, note = '') {
        // Laterality (left/right) is user-controlled in the UI — never let an AI
        // suggestion change it, even if the model returns it (belt-and-suspenders
        // alongside excluding it from the prompt). Generic across paired limbs.
        const lateralityNames = new Set(
            (this.currentModel?.parameters || []).filter(p => p.role === 'laterality' || p.role === 'variant').map(p => p.name));
        // Apply suggested values to parameters
        for (const [paramName, value] of Object.entries(suggestions)) {
            if (lateralityNames.has(paramName)) continue;
            if (this.parameters.hasOwnProperty(paramName)) {
                // Same path as a user edit: control, value label and slider fill follow.
                this.setParameterValue(paramName, value);
            }
        }

        // Update editor and render
        this.updateEditor();
        this.validateParameters();
        return this.renderPreview(note);
    }

    // ── Chat with this model ──────────────────────────────────────────────
    // Questions and change requests about the open model. The server grounds the AI in the
    // model definition and validates proposed changes (POST /api/ai/chat); here they are
    // applied like a user edit, listed under the answer, and can be undone.

    resetChat() {
        this.chatHistory = [];
        const log = document.getElementById('model-chat-log');
        if (log) log.replaceChildren();
        const clear = document.getElementById('model-chat-clear');
        if (clear) clear.hidden = true;
    }

    _chatT(key, fallback) {
        const v = window.t ? t(key) : fallback;
        return v === key ? fallback : v;
    }

    _chatBubble(role, text, extraClass = '') {
        const log = document.getElementById('model-chat-log');
        const div = document.createElement('div');
        div.className = `chat-msg ${role}${extraClass ? ' ' + extraClass : ''}`;
        div.textContent = text;
        log.appendChild(div);
        log.scrollTop = log.scrollHeight;
        document.getElementById('model-chat-clear').hidden = false;
        return div;
    }

    _paramLabel(name) {
        const p = this.currentModel?.parameters.find(x => x.name === name);
        return (p && this.locField(p, 'label')) || this.formatParamName(name);
    }

    // Apply validated changes like edits in the Parameters tab (with the auto-link cascade for
    // parameters the AI did not set itself). Returns the values before, for undo.
    _applyChatChanges(changes) {
        const before = { ...this.parameters };
        for (const [name, value] of Object.entries(changes)) {
            this.setParameterValue(name, value);
            if (this.autoLink && this.dependencyGraph[name] && typeof value === 'number') {
                for (const dep of this.dependencyGraph[name]) {
                    if (Object.prototype.hasOwnProperty.call(changes, dep.param)) continue;
                    const d = this.currentModel.parameters.find(p => p.name === dep.param);
                    if (!d) continue;
                    let v = value * dep.ratio;
                    if (d.min !== undefined) v = Math.max(d.min, v);
                    if (d.max !== undefined) v = Math.min(d.max, v);
                    this.setParameterValue(dep.param, v);
                }
            }
        }
        this.updateEditor();
        this.validateParameters();
        this.renderPreview();
        return before;
    }

    async sendChatMessage() {
        const input = document.getElementById('model-chat-input');
        const text = (input?.value || '').trim();
        if (!text || this.chatBusy || !this.currentModel) return;
        this.chatBusy = true;
        const send = document.getElementById('model-chat-send');
        if (send) send.disabled = true;
        input.value = '';

        this._chatBubble('user', text);
        this.chatHistory.push({ role: 'user', content: text });
        const pending = this._chatBubble('assistant', this._chatT('chat.thinking', 'Thinking…'), 'pending');
        const modelId = this.currentModel.id;

        try {
            const res = await Auth.fetchWithAuth('/api/ai/chat', {
                method: 'POST',
                body: JSON.stringify({
                    provider: document.getElementById('ai-provider')?.value || 'anthropic',
                    model_id: modelId,
                    messages: this.chatHistory.slice(-20),
                    values: this.parameters,
                    render_error: this.lastRenderError ? this.lastRenderError.slice(0, 1000) : undefined,
                    lang: (window.I18n && I18n.getLang && I18n.getLang()) === 'pt' ? 'pt' : 'en',
                }),
            });
            const data = await res.json();
            if (!res.ok) throw new Error(data.error || `HTTP ${res.status}`);
            if (this.currentModel?.id !== modelId) return;   // model switched meanwhile

            pending.remove();
            const bubble = this._chatBubble('assistant', data.reply || '');
            const changes = data.changes || {};
            const names = Object.keys(changes);
            if (names.length || (data.rejected || []).length) {
                const list = document.createElement('ul');
                list.className = 'chat-changes';
                let before = null;
                if (names.length) {
                    before = this._applyChatChanges(changes);
                    const head = document.createElement('li');
                    head.className = 'rejected';
                    head.textContent = this._chatT('chat.changed', 'Changed:');
                    list.appendChild(head);
                    for (const n of names) {
                        const li = document.createElement('li');
                        li.textContent = `${this._paramLabel(n)}: ${before[n]} → ${changes[n]}`;
                        list.appendChild(li);
                    }
                }
                for (const r of data.rejected || []) {
                    const li = document.createElement('li');
                    li.className = 'rejected';
                    const why = r.reason === 'chosen by the user'
                        ? this._chatT('chat.reasonFixed', 'chosen by you in "About the prosthesis"')
                        : this._chatT('chat.reasonOther', 'not valid for this model');
                    li.textContent = `${this._chatT('chat.notChanged', 'Not changed:')} ${this._paramLabel(r.name)} (${why})`;
                    list.appendChild(li);
                }
                bubble.appendChild(list);
                if (before) {
                    const undo = document.createElement('button');
                    undo.type = 'button';
                    undo.className = 'chat-undo';
                    undo.textContent = this._chatT('chat.undo', 'Undo');
                    undo.addEventListener('click', () => {
                        if (this.currentModel?.id !== modelId) return;
                        const restore = {};
                        for (const [k, v] of Object.entries(before)) if (this.parameters[k] !== v) restore[k] = v;
                        for (const [k, v] of Object.entries(restore)) this.setParameterValue(k, v);
                        this.updateEditor();
                        this.validateParameters();
                        this.renderPreview();
                        undo.disabled = true;
                        undo.textContent = this._chatT('chat.undone', 'Undone');
                        this.chatHistory.push({ role: 'user', content: `[I undid those changes: ${Object.keys(restore).join(', ')}]` });
                        this.chatHistory.push({ role: 'assistant', content: '{"reply": "OK.", "changes": {}}' });
                    });
                    bubble.appendChild(undo);
                }
            }
            // Keep the assistant's turns in the format it answers in, with what was actually applied.
            this.chatHistory.push({ role: 'assistant', content: JSON.stringify({ reply: data.reply || '', changes }) });
        } catch (err) {
            pending.remove();
            this._chatBubble('assistant', this._chatT('chat.error', 'The assistant could not answer: ') + err.message, 'error');
            this.chatHistory.pop();   // drop the unanswered question so the history stays paired
        } finally {
            this.chatBusy = false;
            if (send) send.disabled = false;
            input.focus();
        }
    }

    // ── Population baselines ──────────────────────────────────────────────

    // What the last applied baseline did, per parameter, in a collapsed <details> at the
    // top of the Parameters tab: reading it is optional, the summary line is all that shows.
    // data: the /model-parameters response (applied, clamped {name,from,to}, skipped).
    showBaselineReport(data) {
        const box = document.getElementById('baseline-report');
        if (!box) return;
        const defs = new Map((this.currentModel?.parameters || []).map(p => [p.name, p]));
        const label = name => {
            const def = defs.get(name);
            return this.escapeAttr((def && this.locField(def, 'label')) || this.formatParamName(name));
        };
        const clamped = new Map((data.clamped || []).map(c => [c.name, c]));
        const applied = data.applied || [];
        const skipped = data.skipped || [];
        const row = (name, cls, text) =>
            `<li class="br-${cls}"><span class="br-name">${label(name)}</span><span class="br-val">${text}</span></li>`;
        const rows = [
            ...applied.map(n => clamped.has(n)
                ? row(n, 'clamped', t('br.clamped', { from: clamped.get(n).from, to: clamped.get(n).to }))
                : row(n, 'applied', t('br.applied', { v: data.parameters[n] }))),
            ...skipped.map(n => row(n, 'skipped', t('br.skipped'))),
        ];
        document.getElementById('baseline-report-summary').textContent = t('br.summary', {
            group: data.group_name, n: applied.length, c: clamped.size, s: skipped.length,
        });
        document.getElementById('baseline-report-list').innerHTML = rows.join('');
        box.open = false;
        box.hidden = false;
    }

    hideBaselineReport() {
        const box = document.getElementById('baseline-report');
        if (box) box.hidden = true;
    }

    // Seed the model from an imported population profile. The server maps the
    // profile's anatomical measurements onto this model's parameters (clamped
    // to each parameter's bounds); we just apply and render.

    async loadPopulationBaselines() {
        const select = document.getElementById('baseline-select');
        const applyBtn = document.getElementById('baseline-apply-btn');
        if (!select) return;
        if (!Auth.isAuthenticated()) return;

        try {
            const res = await Auth.fetchWithAuth('/api/anthropometric/options');
            if (!res.ok) return;
            const profiles = await res.json();

            select.innerHTML = profiles.length
                ? `<option value="">${t('cfg.baselineSelect')}</option>`
                : `<option value="">${t('cfg.baselineNone')}</option>`;

            for (const p of profiles) {
                const opt = document.createElement('option');
                opt.value = p.id;
                const n = p.sample_size ? ` · n=${p.sample_size}` : '';
                opt.textContent = `${p.group_name}${n}`;
                select.appendChild(opt);
            }
            if (applyBtn) applyBtn.disabled = !select.value;
        } catch {
            /* baseline picker is optional — ignore load failures */
        }
    }

    async applyPopulationBaseline() {
        const select = document.getElementById('baseline-select');
        if (!select || !select.value || !this.currentModel) return;

        this.updateStatus(t('st.baselineLoading'), '');
        try {
            const res = await Auth.fetchWithAuth(
                `/api/anthropometric/${encodeURIComponent(select.value)}/model-parameters` +
                `?model_id=${encodeURIComponent(this.currentModel.id)}`,
            );
            const data = await res.json();
            if (!res.ok) throw new Error(data.error || 'Failed to load baseline');

            const parts = [t('st.baselineApplied', { n: data.applied.length, group: data.group_name })];
            if (data.clamped && data.clamped.length) {
                parts.push(t('st.baselineClamped', { n: data.clamped.length }));
            }
            if (data.uncertainty) {
                const level = t('st.level.' + data.uncertainty);
                parts.push(t('st.baselineCompleteness', { level: level.startsWith('st.') ? data.uncertainty : level }));
            }

            // As after AI suggestions: show the applied values, and wait for the render so
            // the summary leads the final status line instead of being overwritten by it.
            this.showConfigTab('params');
            this.showBaselineReport(data);
            await this.applySuggestions(data.parameters, parts.join(' · '));
        } catch (error) {
            this.updateStatus(t('st.baselineError', { msg: error.message }), 'error');
        }
    }
}

// Initialize the application when DOM is ready
document.addEventListener('DOMContentLoaded', () => {
    window.parameterEditor = new ParameterEditor();
});
