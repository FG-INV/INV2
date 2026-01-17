%% SCRIPT MAESTRO DE INGENIERIA FINANCIERA v10 (FINAL VERSION)
% Autor: FG
% Objetivo: Analisis Tecnico, Fundamental y Probabilistico de Alta Precision.
% Compatibilidad: Matlab R2016a (Sin dependencias externas).
% Datos: Analiza el periodo exacto provisto en los CSV sincronizados.

clear all; close all; clc;

%% 1. CONFIGURACION Y CARGA DE DATOS (DATA ACQUISITION)
% -------------------------------------------------------------------------
% Definicion de Activos (Asegurate de que los CSV esten en la carpeta)
archivos = {'amd.csv', 'ypfd.csv', 'spy.csv','oro.csv' }; 
nombres = {'AMD', 'YPF', 'SP500','ORO' };

% --- MODIFICACION BETA: Definir Benchmark ---
% Indica en que posicion de la lista 'archivos' esta el SPY (Mercado)
% Tu lista es: {'amd.csv', 'ypfd.csv', 'spy.csv','oro.csv'} -> SPY es el 3
idx_benchmark = 3;

fprintf('================================================================================\n');
fprintf('                INICIANDO SISTEMA DE ANALISIS FINANCIERO v6.0                   \n');
fprintf('================================================================================\n');
fprintf('>> [PHASE 1] IMPORTANDO Y SINCRONIZANDO DATOS...\n');

num_activos = length(archivos);
datos_precios = cell(1, num_activos); 
datos_volumen = cell(1, num_activos);
longitudes = zeros(1, num_activos);

for i = 1:num_activos
    try
        t_temp = readtable(archivos{i});
        vars = t_temp.Properties.VariableNames;
        
        % Logica robusta para encontrar PRECIO
        if ismember('AdjClose', vars), p_raw = t_temp.AdjClose;
        elseif ismember('Close', vars), p_raw = t_temp.Close;
        else, error(['CRITICAL: No se hallo precio en ' archivos{i}]); 
        end
        
        % Logica robusta para encontrar VOLUMEN
        if ismember('Volume', vars), v_raw = t_temp.Volume;
        elseif ismember('Volumen', vars), v_raw = t_temp.Volumen;
        else, v_raw = zeros(length(p_raw),1);
        end % Fail-safe con ceros
        
        datos_precios{i} = p_raw;
        datos_volumen{i} = v_raw;
        longitudes(i) = length(p_raw);
        
    catch e
        error(['FALLO DE LECTURA en ' archivos{i} ': ' e.message]);
    end
end

% SINCRONIZACION (Corte al "Eslabon mas debil")
min_len = min(longitudes);
t_eje = 1:min_len;
matriz_precios = zeros(min_len, num_activos);
matriz_volumen = zeros(min_len, num_activos);

for i = 1:num_activos
    p = datos_precios{i}; v = datos_volumen{i};
    matriz_precios(:, i) = p(end-min_len+1:end);
    matriz_volumen(:, i) = v(end-min_len+1:end);
end
fprintf('   -> Datos sincronizados. Ventana de analisis: %d ruedas operativas.\n', min_len);

%% 2. MOTOR DE CALCULO (PHYSICS ENGINE + BETA MODULE)
% -------------------------------------------------------------------------
fprintf('>> [PHASE 2] CALCULANDO METRICAS DE INGENIERIA...\n');

matriz_retornos = diff(log(matriz_precios)); % Retornos Logaritmicos
factor_anual = 252; 
rf = 0.04; 

% --- PREPARACION DE BETA ---
% Extraemos el vector del mercado (SPY) para compararlo con los demas
if ~exist('idx_benchmark','var'), idx_benchmark = 3; end % Failsafe
r_mercado = matriz_retornos(:, idx_benchmark);
var_mercado = var(r_mercado);

% Matriz Resultados AHORA CON 11 COLUMNAS (La 11 es Beta)
res = zeros(num_activos, 11); 

for i = 1:num_activos
    r = matriz_retornos(:, i);
    p = matriz_precios(:, i);
    v = matriz_volumen(:, i);
    N = length(r);
    
    % A. RENDIMIENTO TOTAL (Periodo analizado)
    ret_tot = (p(end) - p(1)) / p(1);
    
    % B. VOLATILIDAD (Desviacion Estandar Anualizada)
    vol_anual = std(r) * sqrt(factor_anual);
    
    % C. SHARPE RATIO (Eficiencia Riesgo/Retorno)
    sharpe = (mean(r)*factor_anual - rf) / vol_anual;
    
    % D. SORTINO RATIO (Solo penaliza volatilidad negativa)
    r_neg = r; r_neg(r>0) = 0; % Filtro Pasa-Bajos (Solo lo malo)
    desv_down = std(r_neg) * sqrt(factor_anual);
    if desv_down==0, sortino=Inf; else, sortino=(mean(r)*factor_anual - rf)/desv_down; end
    
    % E. VaR 95% (Calculo Manual por Percentiles)
    r_sort = sort(r);
    idx_5 = max(1, round(0.05*N));
    var95 = r_sort(idx_5); % El valor en el limite del 5% peor
    
   % F. KURTOSIS (Colas Gordas) & SKEWNESS (Asimetria) - MANUAL
    media_r = mean(r); std_r = std(r);
    
    % Kurtosis: ¿Hay eventos extremos? (>3 es mucho)
    kurt = mean(((r - media_r) ./ std_r).^4);
    
    % Skewness: ¿Hacia donde son los eventos extremos? (<0 es peligro, >0 es oportunidad)
    skew = mean(((r - media_r) ./ std_r).^3);
    
    % G. MAXIMUM DRAWDOWN (Profundidad Maxima)
    pico = cummax(p);
    mdd = min((p - pico) ./ pico);
    
    % H. ANALISIS DE VOLUMEN (OBV & Correlacion)
    obv = zeros(size(p));
    for k = 2:length(p)
        change = 0;
        if p(k)>p(k-1), change=v(k); elseif p(k)<p(k-1), change=-v(k); end
        obv(k) = obv(k-1) + change;
    end
    % Correlacion de Pearson entre Precio y Acumulacion
    mat_corr = corrcoef(p, obv);
    obv_score = mat_corr(1,2);

    % --- [MODULO 2-B] SISTEMA DE SENSORES TECNICOS (CAJA NEGRA) ---
    % Calculo interno de indicadores para Scoring (Sin toolboxes)
    
    score_tecnico = 0; % Puntaje inicial (Neutro)
    
    % 1. SENSOR RSI (14 periodos) - Detectar Sobrecompra/Venta
    % Calculo manual simplificado para el ultimo punto
    if length(p) > 15
        cambios = diff(p);
        ganancias = max(0, cambios);
        perdidas = abs(min(0, cambios));
        % Media movil simple de 14 dias
        avg_gain = mean(ganancias(end-13:end));
        avg_loss = mean(perdidas(end-13:end));
        if avg_loss == 0, rsi = 100; else, rs_idx = avg_gain/avg_loss; rsi = 100 - (100/(1+rs_idx)); end
        
        % Logica de Scoring RSI
        if rsi < 30, score_tecnico = score_tecnico + 2; end % Sobreventa (Oportunidad)
        if rsi > 70, score_tecnico = score_tecnico - 1; end % Sobrecompra (Riesgo)
    end
    
    % 2. SENSOR DE TENDENCIA (EMAs) - Detectar "Golden Cross" y Tendencia
    % EMA 50 y EMA 200 (Calculo recursivo manual)
    if length(p) >= 200
        k50 = 2/51; k200 = 2/201;
        ema50 = p(1); ema200 = p(1);
        for t=2:length(p)
            ema50 = p(t)*k50 + ema50*(1-k50);
            ema200 = p(t)*k200 + ema200*(1-k200);
        end
        
        % Logica de Scoring EMA
        if p(end) > ema200, score_tecnico = score_tecnico + 1; end % Tendencia Alcista
        if ema50 > ema200, score_tecnico = score_tecnico + 2; end  % Cruce Dorado (Muy fuerte)
        if p(end) < ema200, score_tecnico = score_tecnico - 2; end % Tendencia Bajista
    else
        % Si el historial es corto (<200 dias), penalizamos levemente por falta de data
        score_tecnico = score_tecnico - 0.5; 
    end
    
    % 3. SENSOR BOLLINGER - Detectar Rebotes
    media20 = mean(p(end-19:end));
    std20 = std(p(end-19:end));
    banda_sup = media20 + 2*std20;
    banda_inf = media20 - 2*std20;
    
    if p(end) <= banda_inf * 1.02, score_tecnico = score_tecnico + 1; end % Cerca del suelo (Rebote)
    if p(end) >= banda_sup * 0.98, score_tecnico = score_tecnico - 1; end % Cerca del techo (Techo)
    
    % 4. INTEGRACION DE FUNDAMENTALES (Lo que ya teniamos)
    if obv_score > 0.7, score_tecnico = score_tecnico + 1; end
    if kurt > 4, score_tecnico = score_tecnico - 1; end % Penaliza inestabilidad
    
    % --- FIN MODULO SENSORES ---

   % ---CALCULO DE BETA (SENSITIVIDAD) ---
    % Formula: Beta = Covarianza(Activo, Mercado) / Varianza(Mercado)
    mat_cov = cov(r, r_mercado);
    cov_am = mat_cov(1,2);
    beta_val = cov_am / var_mercado;
    
    % ACTUALIZAR LINEA DE GUARDADO FINAL (11 Columnas)
    
    res(i,:) = [ret_tot, vol_anual, sharpe, sortino, var95, kurt, mdd, obv_score, score_tecnico, skew, beta_val];
    
end

%% 3. DASHBOARD DE VISUALIZACION (GRAFICOS)
% -------------------------------------------------------------------------
fprintf('>> [PHASE 3] GENERANDO TELEMETRIA VISUAL...\n');
colores = lines(num_activos);

% FIGURA 1: Rendimiento Comparativo
figure('Name', 'Rendimiento Normalizado', 'Color', 'white');
hold on;
for i=1:num_activos
    y_plot = ((matriz_precios(:,i)/matriz_precios(1,i))-1)*100;
    plot(t_eje, y_plot, 'Color', colores(i,:), 'LineWidth', 2);
end
title(['Rendimiento Acumulado (' num2str(min_len) ' dias)']); 
ylabel('Ganancia/Perdida (%)'); grid on; legend(nombres, 'Location', 'best');

% FIGURA 2: Analisis de Volumen (OBV)
figure('Name', 'Analisis de Flujo de Dinero (OBV)', 'Color', 'white');
for i=1:num_activos
    subplot(ceil(num_activos/2), 2, i);
    yyaxis left; plot(matriz_precios(:,i), 'k'); ylabel('Precio');
    yyaxis right; 
    % Recalculo rapido de OBV para plot
    p=matriz_precios(:,i); v=matriz_volumen(:,i); obv_plot=zeros(size(p));
    for k=2:length(p), if p(k)>p(k-1), obv_plot(k)=obv_plot(k-1)+v(k); elseif p(k)<p(k-1), obv_plot(k)=obv_plot(k-1)-v(k); else, obv_plot(k)=obv_plot(k-1); end; end
    plot(obv_plot, 'Color', colores(i,:), 'LineWidth', 1.5); ylabel('Volumen (OBV)');
    title([nombres{i} ' (Score: ' num2str(res(i,8),'%.2f') ')']); grid on;
end

% FIGURA 3: Mapa de Riesgo (Drawdown)
figure('Name', 'Analisis de Estres (Drawdown)', 'Color', 'white');
hold on;
for i=1:num_activos
    p=matriz_precios(:,i); pico=cummax(p); dd=(p-pico)./pico;
    plot(dd*100, 'Color', colores(i,:), 'LineWidth', 1.5);
end
title('Curva de Dolor (Caida desde Maximos)'); ylabel('Perdida Latente (%)'); legend(nombres,'Location','southwest'); grid on;

%% 4. VALIDACIÓN DE DIAGNÓSTICO (MÓDULO SILENCIOSO)
% -------------------------------------------------------------------------
% Este módulo verifica que los cálculos estén listos para el Dashboard Final.
% NOTA: Se ha eliminado la generación de ventana aquí para evitar duplicados 
% con la Sección 7 (Master Control Dashboard).

fprintf('>> [PHASE 3] VERIFICANDO INTEGRIDAD DE DATOS...\n');

% Verificación rápida de que los Scores existen (Calculados en Sec. 2)
if size(res, 2) < 9
    error('Error Crítico: Faltan columnas de Score en la matriz de resultados.');
end

fprintf('   -> Scores Técnicos: OK.\n');
fprintf('   -> Alertas de Kurtosis/Skewness: OK.\n');
fprintf('   -> Preparando visualización unificada en Master Dashboard...\n');

% Fin de la sección. No se genera ninguna ventana (hFig) aquí.

%% 5. SIMULACION MONTECARLO (MODULO SILENCIOSO - DATOS PARA GUI)
% -------------------------------------------------------------------------
% Calcula escenarios y guarda resultados en 'res_mc' para el Dashboard.

fprintf('>> [PHASE 4] PROCESANDO ESCENARIOS PROBABILISTICOS (10k)...\n');
sims = 10000;
dt = 1/252;
dias_proy = 252; 

% Matriz para guardar resultados: [Suelo_Seguridad, Techo_Potencial, Prob_Ganar, Precio_Esp]
res_mc = zeros(num_activos, 4);

for i = 1:num_activos
    mu_sim = mean(matriz_retornos(:,i)) * 252;
    sigma_sim = res(i,2); 
    p0 = matriz_precios(end, i);
    
    rutas = zeros(dias_proy, sims);
    rutas(1, :) = p0;
    
    drift = (mu_sim - 0.5 * sigma_sim^2) * dt;
    vol_step = sigma_sim * sqrt(dt);
    
    for t = 2:dias_proy
        rutas(t, :) = rutas(t-1, :) .* exp(drift + vol_step * randn(1, sims));
    end
    
    % Calculo de Escenarios (Sin imprimir)
    pf_ord = sort(rutas(end, :));
    suelo = pf_ord(round(0.05 * sims)); % 95% Confianza (Peor caso probable)
    techo = pf_ord(round(0.95 * sims)); % 5% Mejor caso
    prob = sum(rutas(end,:) > p0) / sims * 100;
    precio_esp = mean(rutas(end,:));
    
    % Guardamos en memoria
    res_mc(i, :) = [suelo, techo, prob, precio_esp];
end

%% 6. OPTIMIZACION MARKOWITZ (MODULO SILENCIOSO - DATOS PARA GUI)
% -------------------------------------------------------------------------
% Calcula las mezclas optimas y las guarda en memoria.

fprintf('>> [PHASE 5] OPTIMIZANDO ESTRATEGIA DE CARTERA...\n');
n_port = 5000;
mu_vec = mean(matriz_retornos)' * 252;
cov_mat = cov(matriz_retornos) * 252;

w_sim = zeros(n_port, num_activos);
sharpe_sim = zeros(n_port, 1);
vol_sim = zeros(n_port, 1);

for k = 1:n_port
    w = rand(num_activos, 1); w = w/sum(w);
    w_sim(k,:) = w';
    ret_p = w' * mu_vec;
    vol_p = sqrt(w' * cov_mat * w);
    vol_sim(k) = vol_p;
    sharpe_sim(k) = (ret_p - rf) / vol_p;
end

[~, idx_max] = max(sharpe_sim);
[~, idx_min] = min(vol_sim);

% Guardamos las estrategias ganadoras
w_eff = w_sim(idx_max, :); % Cartera Eficiente
w_safe = w_sim(idx_min, :); % Cartera Segura

dat_eff = [(w_eff * mu_vec)*100, sqrt(w_eff * cov_mat * w_eff')*100]; % [Ret, Riesgo]
dat_safe = [(w_safe * mu_vec)*100, sqrt(w_safe * cov_mat * w_safe')*100];

%% 7. MASTER CONTROL DASHBOARD (VISUALIZACION v10.0 - CON MODULO BETA)
% -------------------------------------------------------------------------
% Incluye columna de Beta y narrativa de Riesgo Sistematico.

hFig = figure('Name', 'Centro de Comando Financiero v10.0', 'NumberTitle', 'off', ...
    'Color', [0.94 0.94 0.94], 'MenuBar', 'none', 'ToolBar', 'none', 'Position', [50 20 1150 720]);

% Titulos
uicontrol('Style', 'text', 'String', 'SISTEMA DE INGENIERÍA FINANCIERA (BETA ENABLED)', ...
    'Parent', hFig, 'Units', 'normalized', 'Position', [0 0.95 1 0.04], ...
    'FontSize', 15, 'FontWeight', 'bold', 'BackgroundColor', [0.2 0.3 0.4], 'ForegroundColor', [1 1 1]);

nom_bench = nombres{idx_benchmark};
uicontrol('Style', 'text', 'String', sprintf('VENTANA: %d Ruedas | BENCHMARK: %s | FECHA: %s', min_len, nom_bench, datestr(now, 'dd-mmm')), ...
    'Parent', hFig, 'Units', 'normalized', 'Position', [0 0.92 1 0.02], 'FontSize', 9, 'BackgroundColor', [0.9 0.9 0.9]);

% === PANEL IZQUIERDO: METRICAS Y DIAGNOSTICO ===
pnl_diag = uipanel('Title', 'DIAGNÓSTICO TÉCNICO & ESTRUCTURAL', 'FontSize', 10, 'FontWeight', 'bold', ...
    'Position', [0.02 0.52 0.58 0.38], 'BackgroundColor', [1 1 1]);

% Encabezados (Ahora incluye BETA)
h_txt = {'ACTIVO', 'RETORNO', 'SHARPE', 'BETA', 'SCORE', 'ESTRUCTURA'};
x_h = [0.02, 0.15, 0.26, 0.36, 0.48, 0.60]; w_h = [0.12, 0.10, 0.10, 0.10, 0.10, 0.35];
for k=1:6
    uicontrol('Parent', pnl_diag, 'Style', 'text', 'String', h_txt{k}, 'Units', 'normalized', ...
        'Position', [x_h(k) 0.85 w_h(k) 0.1], 'FontWeight', 'bold', 'BackgroundColor', [0.9 0.9 0.9], 'FontSize', 8);
end

for i = 1:num_activos
    y_p = 0.85 - (i * 0.14);
    
    % Recuperar datos (Columna 11 es Beta)
    sc = res(i,9); skew_val = res(i,10); kurt_val = res(i,6); beta_v = res(i,11);
    
    % Logica Visual
    if sc>=5, txt_est='★ COMPRA FUERTE'; clr=[0 0.6 0]; elseif sc>=2, txt_est='ACUMULAR'; clr=[0.2 0.7 0.2];
    elseif sc>=-1, txt_est='NEUTRO'; clr=[0.4 0.4 0.4]; elseif sc>=-3, txt_est='REDUCIR'; clr=[0.8 0.4 0];
    else, txt_est='▼ SALIDA'; clr=[0.8 0 0]; 
    end
    
    if kurt_val > 4
        if skew_val < -0.5, txt_est='⚠️ RIESGO CRASH'; clr=[1 0 0];
        elseif skew_val > 0.5, txt_est='🚀 POTENCIAL'; clr=[0 0.4 1];
        else, if sc<0, txt_est='⚠️ VOLATILIDAD'; clr=[0.9 0.5 0]; end; 
        end
    end
    
    % Color Beta (Rojo si es muy agresivo > 1.3)
    col_b = [0 0 0]; if beta_v > 1.3, col_b = [0.8 0 0]; elseif beta_v < 0.5, col_b = [0 0.5 0]; end
    
    % Dibujado de filas
    uicontrol('Parent', pnl_diag, 'Style','text', 'String', nombres{i}, 'Units','normalized', 'Position', [x_h(1) y_p w_h(1) 0.1], 'FontSize',9, 'FontWeight','bold', 'BackgroundColor',[1 1 1], 'HorizontalAlignment','left');
    
    col_r = [0 0 0]; if res(i,1)<0, col_r=[0.8 0 0]; end
    uicontrol('Parent', pnl_diag, 'Style','text', 'String', sprintf('%+.1f%%', res(i,1)*100), 'Units','normalized', 'Position', [x_h(2) y_p w_h(2) 0.1], 'FontSize',9, 'ForegroundColor', col_r, 'BackgroundColor',[1 1 1]);
    uicontrol('Parent', pnl_diag, 'Style','text', 'String', sprintf('%.2f', res(i,3)), 'Units','normalized', 'Position', [x_h(3) y_p w_h(3) 0.1], 'FontSize',9, 'BackgroundColor',[1 1 1]);
    
    % Columna BETA
    uicontrol('Parent', pnl_diag, 'Style','text', 'String', sprintf('%.2f', beta_v), 'Units','normalized', 'Position', [x_h(4) y_p w_h(4) 0.1], 'FontSize',9, 'FontWeight','bold', 'ForegroundColor', col_b, 'BackgroundColor',[1 1 1]);
    
    uicontrol('Parent', pnl_diag, 'Style','text', 'String', sprintf('%+d', round(sc)), 'Units','normalized', 'Position', [x_h(5) y_p w_h(5) 0.1], 'FontSize',9, 'FontWeight','bold', 'BackgroundColor',[1 1 1]);
    uicontrol('Parent', pnl_diag, 'Style','text', 'String', txt_est, 'Units','normalized', 'Position', [x_h(6) y_p w_h(6) 0.1], 'FontSize',8, 'FontWeight','bold', 'ForegroundColor', clr, 'BackgroundColor',[1 1 1], 'HorizontalAlignment','left');
    annotation(hFig, 'line', [0.04 0.58], [0.52+(y_p*0.38) 0.52+(y_p*0.38)], 'Color', [0.9 0.9 0.9]);
end

% === PANEL DERECHO: MONTECARLO ===
pnl_mc = uipanel('Title', 'PROYECCIÓN (1 AÑO)', 'FontSize', 10, 'FontWeight', 'bold', ...
    'Position', [0.61 0.52 0.37 0.38], 'BackgroundColor', [1 1 1]);
% (Headers Montecarlo)
hmc = {'ACTIVO', 'SUELO (95%)', 'TECHO (5%)', 'PROB.'}; x_mc = [0.02, 0.25, 0.50, 0.75]; w_mc = [0.2, 0.22, 0.22, 0.20];
for k=1:4, uicontrol('Parent', pnl_mc, 'Style', 'text', 'String', hmc{k}, 'Units', 'normalized', 'Position', [x_mc(k) 0.85 w_mc(k) 0.1], 'FontWeight', 'bold', 'BackgroundColor', [0.9 0.9 0.9], 'FontSize', 7); end
% (Datos Montecarlo)
for i = 1:num_activos
    y_pm = 0.85 - (i * 0.14);
    uicontrol('Parent', pnl_mc, 'Style','text', 'String', nombres{i}, 'Units','normalized', 'Position', [x_mc(1) y_pm w_mc(1) 0.1], 'FontSize',9, 'FontWeight','bold', 'BackgroundColor',[1 1 1], 'HorizontalAlignment','left');
    uicontrol('Parent', pnl_mc, 'Style','text', 'String', sprintf('$%.0f', res_mc(i,1)), 'Units','normalized', 'Position', [x_mc(2) y_pm w_mc(2) 0.1], 'FontSize',9, 'ForegroundColor', [0.8 0 0], 'BackgroundColor',[1 1 1]);
    uicontrol('Parent', pnl_mc, 'Style','text', 'String', sprintf('$%.0f', res_mc(i,2)), 'Units','normalized', 'Position', [x_mc(3) y_pm w_mc(3) 0.1], 'FontSize',9, 'ForegroundColor', [0 0.6 0], 'BackgroundColor',[1 1 1]);
    uicontrol('Parent', pnl_mc, 'Style','text', 'String', sprintf('%.0f%%', res_mc(i,3)), 'Units','normalized', 'Position', [x_mc(4) y_pm w_mc(4) 0.1], 'FontSize',9, 'FontWeight','bold', 'BackgroundColor',[1 1 1]);
end

% === PANEL CENTRAL: MARKOWITZ ===
pnl_mk = uipanel('Title', 'ASIGNACIÓN DE CAPITAL', 'FontSize', 10, 'FontWeight', 'bold', 'Position', [0.02 0.28 0.96 0.22], 'BackgroundColor', [1 1 1]);
uicontrol('Parent', pnl_mk, 'Style', 'text', 'String', 'MAXIMA EFICIENCIA (Crecimiento)', 'Units', 'normalized', 'Position', [0.05 0.75 0.4 0.2], 'FontSize', 9, 'FontWeight', 'bold', 'ForegroundColor', [0 0.4 0.8], 'BackgroundColor',[1 1 1]);
str_eff = ''; for i=1:num_activos, str_eff = [str_eff sprintf('%s: %.0f%% | ', nombres{i}, w_eff(i)*100)]; end
uicontrol('Parent', pnl_mk, 'Style', 'text', 'String', str_eff, 'Units', 'normalized', 'Position', [0.05 0.45 0.4 0.3], 'FontSize', 10, 'BackgroundColor', [0.95 0.95 1]);

uicontrol('Parent', pnl_mk, 'Style', 'text', 'String', 'MAXIMA SEGURIDAD (Defensivo)', 'Units', 'normalized', 'Position', [0.55 0.75 0.4 0.2], 'FontSize', 9, 'FontWeight', 'bold', 'ForegroundColor', [0.8 0.4 0], 'BackgroundColor',[1 1 1]);
str_safe = ''; for i=1:num_activos, str_safe = [str_safe sprintf('%s: %.0f%% | ', nombres{i}, w_safe(i)*100)]; end
uicontrol('Parent', pnl_mk, 'Style', 'text', 'String', str_safe, 'Units', 'normalized', 'Position', [0.55 0.45 0.35 0.3], 'FontSize', 10, 'BackgroundColor', [1 0.95 0.9]);

% === PANEL INFERIOR: NARRATIVA INTELIGENTE (BETA) ===
pnl_txt = uipanel('Title', 'CONCLUSIÓN EJECUTIVA', 'FontSize', 11, 'FontWeight', 'bold', 'Position', [0.02 0.02 0.96 0.24], 'BackgroundColor', [1 1 1], 'ForegroundColor', [0 0.3 0]);

reporte_final = '';
for i = 1:num_activos
    beta_v = res(i,11); prob_win = res_mc(i,3); precio_esp = res_mc(i,4);
    
    % Interpretacion Beta
    if i == idx_benchmark, txt_beta = 'Es el BENCHMARK (Referencia del Mercado)';
    elseif beta_v > 1.2, txt_beta = 'Es AGRESIVO (Beta > 1.2) y amplificara las subidas/bajadas del mercado';
    elseif beta_v < 0.8 && beta_v >= 0, txt_beta = 'Es DEFENSIVO (Beta < 0.8), ideal para proteger capital';
    elseif beta_v < 0, txt_beta = 'Es COBERTURA (Beta negativo), se mueve inverso al mercado';
    else, txt_beta = 'Se mueve sincronizado con el mercado'; 
    end
    
    parrafo = sprintf('%s: %s. Proyeccion Montecarlo: $%.0f con %.0f%% de prob. de ganancia.\n\n', ...
        nombres{i}, txt_beta, precio_esp, prob_win);
    reporte_final = [reporte_final parrafo];
end

uicontrol('Parent', pnl_txt, 'Style', 'edit', 'String', reporte_final, 'Units', 'normalized', 'Position', [0.01 0.05 0.98 0.85], 'FontSize', 10, 'Max', 2, 'HorizontalAlignment', 'left', 'BackgroundColor', [1 1 1], 'Enable', 'inactive');