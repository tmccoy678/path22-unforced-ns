function render_chord_clock()
% Render the frozen N64 chord-clock pilot without selecting a new event.

here = fileparts(mfilename('fullpath'));
out = fullfile(here,'output');
paper = fullfile(here,'paper');
if ~isfolder(paper)
    mkdir(paper);
end

M = readtable(fullfile(out,'metrics.tsv'),'FileType','text','Delimiter','\t');
P = readtable(fullfile(out,'planes','t0.tsv'),'FileType','text','Delimiter','\t');
a = unique(P.a,'stable');
b = unique(P.b,'stable');
C = reshape(P.vorticity,[numel(a),numel(b)])';
C = C ./ max(C,[],'all');

negative_index = find(M.tangent_orientation < 0,1,'first');
negative_time = M.time(negative_index);
blue = [0.00 0.32 0.52];
orange = [0.90 0.42 0.08];
green = [0.18 0.55 0.32];
purple = [0.45 0.30 0.68];
gray = [0.42 0.42 0.42];
ink = [0.08 0.08 0.08];

fig = figure('Visible','off','Color','w','Units','inches', ...
    'Position',[0.5 0.5 7.25 5.25],'Renderer','painters');
layout = tiledlayout(fig,2,3,'TileSpacing','compact','Padding','compact');
title(layout,'N64 chord-clock pilot: no frozen return event; continuum unresolved', ...
    'FontName','Times New Roman','FontSize',10,'FontWeight','normal','Color',ink);

ax1 = nexttile(layout,1);
imagesc(ax1,a,b,C); set(ax1,'YDir','normal'); axis(ax1,'image');
hold(ax1,'on'); plot(ax1,0,0,'+','Color','w','MarkerSize',7,'LineWidth',0.9);
xlabel(ax1,'$n_1$','Interpreter','latex'); ylabel(ax1,'$n_2$','Interpreter','latex');
title(ax1,'(a) $t=0$ carrier-normal $|\omega|$','Interpreter','latex');

ax2 = nexttile(layout,2);
plot(ax2,M.time,M.tangent_orientation,'Color',blue,'LineWidth',1.15); hold(ax2,'on');
plot(ax2,M.time,M.section_shape_cosine,'--','Color',green,'LineWidth',1.05);
yline(ax2,0,':','Color',gray); xline(ax2,negative_time,':','Color',orange);
ylim(ax2,[-1.05 1.05]);
xlabel(ax2,'$t$','Interpreter','latex'); ylabel(ax2,'signed value','Interpreter','latex');
title(ax2,'(b) tangent clock and shape cosine','Interpreter','latex');
legend(ax2,{'$T(t)\cdot T(0)$','section cosine','zero','first negative'}, ...
    'Interpreter','latex','Location','southwest','Box','off','FontSize',6.5);

ax3 = nexttile(layout,3);
plot(ax3,M.time,M.section_shape_distance,'Color',purple,'LineWidth',1.15); hold(ax3,'on');
plot(ax3,M.time,M.annular_retention,'--','Color',orange,'LineWidth',1.05);
xline(ax3,negative_time,':','Color',gray);
xlabel(ax3,'$t$','Interpreter','latex'); ylabel(ax3,'normalized value','Interpreter','latex');
title(ax3,'(c) section distance and annular retention','Interpreter','latex');
legend(ax3,{'shape distance','annular retention'},'Location','best','Box','off','FontSize',6.5);

ax4 = nexttile(layout,4);
plot(ax4,M.time,M.section_amplitude_ratio,'Color',blue,'LineWidth',1.1); hold(ax4,'on');
plot(ax4,M.time,M.width_major_ratio,'--','Color',green,'LineWidth',1.0);
plot(ax4,M.time,M.width_minor_ratio,'-.','Color',orange,'LineWidth',1.0);
yline(ax4,1,':','Color',gray);
xlabel(ax4,'$t$','Interpreter','latex'); ylabel(ax4,'ratio to $t=0$','Interpreter','latex');
title(ax4,'(d) amplitude and covariance widths','Interpreter','latex');
legend(ax4,{'amplitude','major width','minor width'},'Location','best','Box','off','FontSize',6.5);

ax5 = nexttile(layout,5);
line(ax5,M.centroid_a,M.centroid_b,'Color',blue,'LineWidth',1.1); hold(ax5,'on');
scatter(ax5,M.centroid_a(1),M.centroid_b(1),24,green,'filled');
scatter(ax5,M.centroid_a(end),M.centroid_b(end),28,orange,'filled','^');
axis(ax5,'equal');
xlabel(ax5,'centroid $n_1$','Interpreter','latex'); ylabel(ax5,'centroid $n_2$','Interpreter','latex');
title(ax5,'(e) section-centroid path','Interpreter','latex');
legend(ax5,{'centroid path','$t=0$','$t=0.5$'},'Interpreter','latex', ...
    'Location','best','Box','off','FontSize',6.5);

ax6 = nexttile(layout,6);
yyaxis(ax6,'left');
semilogy(ax6,M.time,M.spectral_tail_fraction,'Color',purple,'LineWidth',1.15); hold(ax6,'on');
yline(ax6,0.005,'--','Color',orange,'LineWidth',0.9);
ylabel(ax6,'spectral-tail fraction','Interpreter','latex');
yyaxis(ax6,'right');
plot(ax6,M.time,M.energy,'Color',blue,'LineWidth',1.05);
ylabel(ax6,'resolved energy','Interpreter','latex');
xlabel(ax6,'$t$','Interpreter','latex');
title(ax6,'(f) resolution gate and energy','Interpreter','latex');

colormap(fig,parula(256));
for ax = [ax1 ax2 ax3 ax4 ax5 ax6]
    set(ax,'FontName','Times New Roman','FontSize',7.5,'LineWidth',0.65, ...
        'TickDir','out','Box','off','Color','w','XColor',ink,'YColor',ink);
    set(ax.Title,'Color',ink,'FontSize',8.0,'FontWeight','normal');
    set(ax.XLabel,'Color',ink); set(ax.YLabel,'Color',ink);
end
legends = findall(fig,'Type','Legend');
for lgd = reshape(legends,1,[])
    lgd.TextColor = ink;
    lgd.Color = 'none';
end

base = fullfile(paper,'Path22_Chord_Clock_N64_Pilot');
exportgraphics(fig,[base '.pdf'],'ContentType','vector','BackgroundColor','white');
exportgraphics(fig,[base '.png'],'Resolution',600,'BackgroundColor','white');
try
    exportgraphics(fig,[base '.svg'],'ContentType','vector','BackgroundColor','white');
catch
    print(fig,[base '.svg'],'-dsvg','-painters');
end
close(fig);
fprintf('CHORD_CLOCK_FIGURE=%s\n',base);
end

