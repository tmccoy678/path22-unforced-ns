#!/usr/bin/env Rscript

options(digits=17)

script_arg <- grep("^--file=", commandArgs(), value=TRUE)[1]
here <- normalizePath(dirname(sub("^--file=", "", script_arg)))
repo <- normalizePath(file.path(here, "..", ".."))
workbench <- normalizePath(file.path(repo, ".."))
out <- file.path(here, "output")
dir.create(out, recursive=TRUE, showWarnings=FALSE)

N <- 64L
box <- 2*pi
dx <- box/N
sigma <- 0.18
target_energy <- 1.0
return_a <- 1176L
return_c <- 1376L
face_n <- 65L
plane_n <- 101L
extents <- c(0.12, 0.18, 0.24, 0.32, 0.48)

cross3 <- function(a,b) c(a[2]*b[3]-a[3]*b[2], a[3]*b[1]-a[1]*b[3], a[1]*b[2]-a[2]*b[1])
unit3 <- function(x) x/sqrt(sum(x*x))
fftn <- function(x) fft(x)
ifftn <- function(x) Re(fft(x, inverse=TRUE)/length(x))

k <- c(0:(N/2-1), seq(-N/2, -1))
kx <- array(rep(k, times=N*N), c(N,N,N))
ky <- array(rep(rep(k, each=N), times=N), c(N,N,N))
kz <- array(rep(k, each=N*N), c(N,N,N))
k2 <- kx*kx + ky*ky + kz*kz
mask <- k2 <= (N/3)^2
k2_safe <- k2
k2_safe[1,1,1] <- 1

path_file <- file.path(workbench, "riemann-green-spiral", "data", "riemann_paths.tsv")
raw <- read.delim(path_file, check.names=FALSE)
p <- raw[raw$path_id == 22, c("x","y","z")]
stopifnot(nrow(p) == 2677, all(is.finite(as.matrix(p))))
d <- sqrt(rowSums((as.matrix(p[-1,]) - as.matrix(p[-nrow(p),]))^2))
s0 <- c(0, cumsum(d))
L0 <- tail(s0,1)
scale <- 0.10
L <- scale*L0
mid <- (apply(p,2,min) + apply(p,2,max))/2
sp <- lapply(p, function(v) splinefun(s0, v, method="natural"))
curve <- function(s) {
  ss <- s/scale
  cbind(pi + scale*(sp[[1]](ss)-mid[1]),
        pi + scale*(sp[[2]](ss)-mid[2]),
        pi + scale*(sp[[3]](ss)-mid[3]))
}
tangent <- function(s) {
  ss <- s/scale
  q <- cbind(sp[[1]](ss, deriv=1), sp[[2]](ss, deriv=1), sp[[3]](ss, deriv=1))
  q/sqrt(rowSums(q*q))
}

sdep <- seq(0, L, length.out=ceiling(L/0.05)+1)
pdep <- curve(sdep)
tdep <- tangent(sdep)
dsdep <- L/(length(sdep)-1)
quad <- rep(dsdep, length(sdep)); quad[c(1,length(quad))] <- dsdep/2
envelope <- sin(pi*sdep/L)^4
phase <- 2*pi*(5*sdep/L + 0.25*sin(2*pi*sdep/L))
primary_score <- envelope*(1+0.40*cos(phase))

deposit <- function(score) {
  A <- list(array(0,c(N,N,N)), array(0,c(N,N,N)), array(0,c(N,N,N)))
  for (m in seq_along(sdep)) {
    g <- pdep[m,]/dx
    lo <- floor(g)
    f <- g-lo
    for (bx in 0:1) for (by in 0:1) for (bz in 0:1) {
      wt <- (if (bx==0) 1-f[1] else f[1]) *
            (if (by==0) 1-f[2] else f[2]) *
            (if (bz==0) 1-f[3] else f[3])
      ix <- (lo[1]+bx) %% N + 1L
      iy <- (lo[2]+by) %% N + 1L
      iz <- (lo[3]+bz) %% N + 1L
      for (cpt in 1:3) {
        A[[cpt]][ix,iy,iz] <- A[[cpt]][ix,iy,iz] + wt*score[m]*tdep[m,cpt]*quad[m]
      }
    }
  }
  A
}

project <- function(v) {
  dot <- kx*v[[1]] + ky*v[[2]] + kz*v[[3]]
  result <- list((v[[1]]-kx*dot/k2_safe)*mask,
                 (v[[2]]-ky*dot/k2_safe)*mask,
                 (v[[3]]-kz*dot/k2_safe)*mask)
  for (j in 1:3) result[[j]][1,1,1] <- 0+0i
  result
}

construct <- function(score) {
  A <- deposit(score)
  filt <- exp(-0.5*sigma*sigma*k2)*mask
  ah <- lapply(A, function(x) fftn(x)*filt)
  uh <- list(1i*(ky*ah[[3]]-kz*ah[[2]]),
             1i*(kz*ah[[1]]-kx*ah[[3]]),
             1i*(kx*ah[[2]]-ky*ah[[1]]))
  uh <- project(uh)
  energy <- 0.5*sum(vapply(uh, function(x) sum(Mod(x)^2), 0.0))/N^6
  lapply(uh, function(x) x*sqrt(target_energy/energy))
}

interp_scalar <- function(a, position) {
  g <- (position %% box)/dx
  lo <- floor(g)
  f <- g-lo
  answer <- 0
  for (bx in 0:1) for (by in 0:1) for (bz in 0:1) {
    wt <- (if (bx==0) 1-f[1] else f[1]) *
          (if (by==0) 1-f[2] else f[2]) *
          (if (bz==0) 1-f[3] else f[3])
    answer <- answer + wt*a[(lo[1]+bx)%%N+1L,
                            (lo[2]+by)%%N+1L,
                            (lo[3]+bz)%%N+1L]
  }
  answer
}

interp_vector <- function(fields, position) {
  vapply(fields, function(a) interp_scalar(a, position), 0.0)
}

uh <- construct(primary_score)
velocity <- lapply(uh, ifftn)
divh <- 1i*(kx*uh[[1]]+ky*uh[[2]]+kz*uh[[3]])
gradrms <- sqrt(sum(k2*(Mod(uh[[1]])^2+Mod(uh[[2]])^2+Mod(uh[[3]])^2))/N^6)
normalized_divergence <- sqrt(sum(Mod(divh)^2)/N^6)/max(gradrms,1e-30)

# Recover the scalar pressure carried implicitly by the Leray projection.
vorticity_hat <- list(1i*(ky*uh[[3]]-kz*uh[[2]]),
                      1i*(kz*uh[[1]]-kx*uh[[3]]),
                      1i*(kx*uh[[2]]-ky*uh[[1]]))
vorticity <- lapply(vorticity_hat, ifftn)
rotation <- list(velocity[[2]]*vorticity[[3]]-velocity[[3]]*vorticity[[2]],
                 velocity[[3]]*vorticity[[1]]-velocity[[1]]*vorticity[[3]],
                 velocity[[1]]*vorticity[[2]]-velocity[[2]]*vorticity[[1]])
rotation_hat <- lapply(rotation,function(value) fftn(value)*mask)
rotation_dot <- kx*rotation_hat[[1]]+ky*rotation_hat[[2]]+kz*rotation_hat[[3]]
bernoulli_pressure_hat <- -1i*rotation_dot/k2_safe
bernoulli_pressure_hat[1,1,1] <- 0+0i
kinetic <- 0.5*(velocity[[1]]^2+velocity[[2]]^2+velocity[[3]]^2)
kinetic_hat <- fftn(kinetic)*mask
pressure_hat <- (bernoulli_pressure_hat-kinetic_hat)*mask
pressure_hat[1,1,1] <- 0+0i
pressure <- ifftn(pressure_hat)
pressure_gradient <- list(ifftn(1i*kx*pressure_hat),
                          ifftn(1i*ky*pressure_hat),
                          ifftn(1i*kz*pressure_hat))
convective_hat <- list(1i*kx*kinetic_hat-rotation_hat[[1]],
                       1i*ky*kinetic_hat-rotation_hat[[2]],
                       1i*kz*kinetic_hat-rotation_hat[[3]])
convective_divergence_hat <- 1i*(kx*convective_hat[[1]]+
                                 ky*convective_hat[[2]]+
                                 kz*convective_hat[[3]])
pressure_poisson_residual_hat <- -k2*pressure_hat+convective_divergence_hat
pressure_poisson_residual <- sqrt(sum(Mod(pressure_poisson_residual_hat)^2))/
  max(sqrt(sum(Mod(convective_divergence_hat)^2)),1e-30)

s_a <- scale*s0[return_a]
s_c <- scale*s0[return_c]
point_a <- as.numeric(curve(s_a))
point_c <- as.numeric(curve(s_c))
tangent_a <- as.numeric(tangent(s_a))
tangent_c <- as.numeric(tangent(s_c))
base_tangent <- unit3(tangent_a+tangent_c)
return_chord <- point_c-point_a
local_normal <- return_chord-sum(return_chord*base_tangent)*base_tangent
local_normal <- unit3(local_normal)
if (local_normal[3] < 0) local_normal <- -local_normal
base_cross <- unit3(cross3(local_normal,base_tangent))
center <- (point_a+point_c)/2
frame_det <- det(cbind(base_tangent,base_cross,local_normal))

integrate_face <- function(center_face, axis_a, axis_b, outward, extent, count) {
  coordinates <- seq(-extent,extent,length.out=count)
  step <- coordinates[2]-coordinates[1]
  weight <- rep(1,count); weight[c(1,count)] <- 0.5
  signed <- 0
  positive <- 0
  negative <- 0
  positive_area <- 0
  negative_area <- 0
  peak_positive <- 0
  peak_negative <- 0
  for (ia in seq_along(coordinates)) for (ib in seq_along(coordinates)) {
    position <- center_face+coordinates[ia]*axis_a+coordinates[ib]*axis_b
    value <- sum(interp_vector(velocity,position)*outward)
    area_weight <- weight[ia]*weight[ib]*step*step
    signed <- signed+value*area_weight
    if (value > 0) {
      positive <- positive+value*area_weight
      positive_area <- positive_area+area_weight
      peak_positive <- max(peak_positive,value)
    } else if (value < 0) {
      negative <- negative-value*area_weight
      negative_area <- negative_area+area_weight
      peak_negative <- max(peak_negative,-value)
    }
  }
  c(signed=signed,positive=positive,negative=negative,
    positive_area=positive_area,negative_area=negative_area,
    peak_positive=peak_positive,peak_negative=peak_negative)
}

sample_face_map <- function(center_face, axis_a, axis_b, outward, extent, count) {
  coordinates <- seq(-extent,extent,length.out=count)
  values <- matrix(0,nrow=count,ncol=count)
  for (ia in seq_along(coordinates)) for (ib in seq_along(coordinates)) {
    position <- center_face+coordinates[ia]*axis_a+coordinates[ib]*axis_b
    values[ia,ib] <- sum(interp_vector(velocity,position)*outward)
  }
  list(coordinates=coordinates,values=values)
}

sample_scalar_map <- function(field, center_face, axis_a, axis_b, extent, count) {
  coordinates <- seq(-extent,extent,length.out=count)
  values <- matrix(0,nrow=count,ncol=count)
  for (ia in seq_along(coordinates)) for (ib in seq_along(coordinates)) {
    position <- center_face+coordinates[ia]*axis_a+coordinates[ib]*axis_b
    values[ia,ib] <- interp_scalar(field,position)
  }
  list(coordinates=coordinates,values=values)
}

integrate_scalar_map <- function(values,extent) {
  count <- nrow(values)
  step <- 2*extent/(count-1)
  weight <- rep(1,count); weight[c(1,count)] <- 0.5
  sum(values*outer(weight,weight))*step*step
}

cosine_similarity <- function(a,b) {
  sum(a*b)/max(sqrt(sum(a*a)*sum(b*b)),1e-30)
}

plane_rows <- list()
volume_rows <- list()
mirror_rows <- list()
pressure_rows <- list()
largest_top <- NULL
largest_bottom <- NULL
largest_pressure_top <- NULL
largest_pressure_bottom <- NULL
for (index in seq_along(extents)) {
  extent <- extents[index]
  plane <- integrate_face(center,base_tangent,base_cross,local_normal,extent,face_n)
  strong_positive <- plane["peak_positive"] >= plane["peak_negative"]
  strong_peak <- if (strong_positive) plane["peak_positive"] else plane["peak_negative"]
  return_peak <- if (strong_positive) plane["peak_negative"] else plane["peak_positive"]
  strong_area <- if (strong_positive) plane["positive_area"] else plane["negative_area"]
  return_area <- if (strong_positive) plane["negative_area"] else plane["positive_area"]
  strong_flux <- if (strong_positive) plane["positive"] else plane["negative"]
  return_flux <- if (strong_positive) plane["negative"] else plane["positive"]
  plane_rows[[index]] <- data.frame(
    extent=extent,signed_flux=plane["signed"],positive_flux=plane["positive"],
    negative_flux=plane["negative"],relative_imbalance=abs(plane["signed"])/max(plane["positive"]+plane["negative"],1e-30),
    strong_sign=if (strong_positive) 1 else -1,strong_peak=strong_peak,return_peak=return_peak,
    peak_ratio=strong_peak/max(return_peak,1e-30),strong_area=strong_area,return_area=return_area,
    return_to_strong_area=return_area/max(strong_area,1e-30),
    return_to_strong_flux=return_flux/max(strong_flux,1e-30))

  faces <- rbind(
    top=integrate_face(center+extent*local_normal,base_tangent,base_cross,local_normal,extent,face_n),
    bottom=integrate_face(center-extent*local_normal,base_tangent,base_cross,-local_normal,extent,face_n),
    tangent_positive=integrate_face(center+extent*base_tangent,base_cross,local_normal,base_tangent,extent,face_n),
    tangent_negative=integrate_face(center-extent*base_tangent,base_cross,local_normal,-base_tangent,extent,face_n),
    cross_positive=integrate_face(center+extent*base_cross,base_tangent,local_normal,base_cross,extent,face_n),
    cross_negative=integrate_face(center-extent*base_cross,base_tangent,local_normal,-base_cross,extent,face_n))
  net <- sum(faces[,"signed"])
  absolute <- sum(faces[,"positive"]+faces[,"negative"])
  volume_rows[[index]] <- data.frame(
    extent=extent,top_flux=faces["top","signed"],bottom_flux=faces["bottom","signed"],
    tangent_positive_flux=faces["tangent_positive","signed"],
    tangent_negative_flux=faces["tangent_negative","signed"],
    cross_positive_flux=faces["cross_positive","signed"],
    cross_negative_flux=faces["cross_negative","signed"],
    net_outward_flux=net,total_absolute_flux=absolute,
    relative_closure=abs(net)/max(absolute,1e-30))

  top_map <- sample_face_map(center+extent*local_normal,base_tangent,base_cross,
                             local_normal,extent,face_n)
  bottom_map <- sample_face_map(center-extent*local_normal,base_tangent,base_cross,
                                -local_normal,extent,face_n)
  top_values <- top_map$values
  bottom_values <- bottom_map$values
  variants <- list(
    direct=bottom_values,
    flip_tangent=bottom_values[face_n:1,,drop=FALSE],
    flip_cross=bottom_values[,face_n:1,drop=FALSE],
    rotate_180=bottom_values[face_n:1,face_n:1,drop=FALSE])
  signed_cosines <- vapply(variants,function(value) cosine_similarity(top_values,value),0.0)
  absolute_cosines <- vapply(variants,function(value) cosine_similarity(abs(top_values),abs(value)),0.0)
  best_signed <- names(which.max(signed_cosines))
  best_absolute <- names(which.max(absolute_cosines))
  top_peak <- which(abs(top_values)==max(abs(top_values)),arr.ind=TRUE)[1,]
  selected_bottom <- variants[[best_absolute]]
  bottom_peak <- which(abs(selected_bottom)==max(abs(selected_bottom)),arr.ind=TRUE)[1,]
  peak_distance <- sqrt(sum((top_peak-bottom_peak)^2))*(2*extent/(face_n-1))
  mirror_rows[[index]] <- data.frame(
    extent=extent,direct_outward_cosine=signed_cosines["direct"],
    flip_tangent_outward_cosine=signed_cosines["flip_tangent"],
    flip_cross_outward_cosine=signed_cosines["flip_cross"],
    rotate_180_outward_cosine=signed_cosines["rotate_180"],
    best_signed_transform=best_signed,best_signed_cosine=max(signed_cosines),
    best_absolute_transform=best_absolute,best_absolute_cosine=max(absolute_cosines),
    top_l2=sqrt(sum(top_values^2)),bottom_l2=sqrt(sum(bottom_values^2)),
    bottom_to_top_l2=sqrt(sum(bottom_values^2))/max(sqrt(sum(top_values^2)),1e-30),
    mirrored_peak_distance=peak_distance)

  pressure_top <- sample_scalar_map(pressure,center+extent*local_normal,
                                    base_tangent,base_cross,extent,face_n)$values
  pressure_bottom <- sample_scalar_map(pressure,center-extent*local_normal,
                                       base_tangent,base_cross,extent,face_n)$values
  pressure_direct_cosine <- cosine_similarity(pressure_top,pressure_bottom)
  pressure_centered_cosine <- cosine_similarity(pressure_top-mean(pressure_top),
                                                pressure_bottom-mean(pressure_bottom))
  pressure_correlation <- cor(as.vector(pressure_top),as.vector(pressure_bottom))
  pressure_force_normal <- integrate_scalar_map(pressure_bottom-pressure_top,extent)
  pressure_rows[[index]] <- data.frame(
    extent=extent,top_mean=mean(pressure_top),bottom_mean=mean(pressure_bottom),
    bottom_minus_top_mean=mean(pressure_bottom)-mean(pressure_top),
    top_min=min(pressure_top),top_max=max(pressure_top),
    bottom_min=min(pressure_bottom),bottom_max=max(pressure_bottom),
    direct_cosine=pressure_direct_cosine,centered_cosine=pressure_centered_cosine,
    pearson_correlation=pressure_correlation,normal_pressure_force=pressure_force_normal)
  if (index == length(extents)) {
    largest_top <- top_values
    largest_bottom <- bottom_values
    largest_pressure_top <- pressure_top
    largest_pressure_bottom <- pressure_bottom
  }
}

plane_summary <- do.call(rbind,plane_rows)
volume_summary <- do.call(rbind,volume_rows)
mirror_summary <- do.call(rbind,mirror_rows)
pressure_summary <- do.call(rbind,pressure_rows)
write.table(plane_summary,file.path(out,"plane_summary.tsv"),sep="\t",row.names=FALSE,quote=FALSE)
write.table(volume_summary,file.path(out,"volume_summary.tsv"),sep="\t",row.names=FALSE,quote=FALSE)
write.table(mirror_summary,file.path(out,"mirror_summary.tsv"),sep="\t",row.names=FALSE,quote=FALSE)
write.table(pressure_summary,file.path(out,"pressure_summary.tsv"),sep="\t",row.names=FALSE,quote=FALSE)

face_coordinates <- seq(-max(extents),max(extents),length.out=face_n)
face_detail <- vector("list",face_n*face_n)
row <- 1L
for (ia in seq_along(face_coordinates)) for (ib in seq_along(face_coordinates)) {
  face_detail[[row]] <- data.frame(
    a=face_coordinates[ia],b=face_coordinates[ib],
    top_outward=largest_top[ia,ib],bottom_outward=largest_bottom[ia,ib],
    bottom_right_handed=largest_bottom[ia,face_n+1L-ib],
    pressure_top=largest_pressure_top[ia,ib],
    pressure_bottom=largest_pressure_bottom[ia,ib])
  row <- row+1L
}
write.table(do.call(rbind,face_detail),file.path(out,"face_detail.tsv"),
            sep="\t",row.names=FALSE,quote=FALSE)

coordinates <- seq(-max(extents),max(extents),length.out=plane_n)
plane_detail <- vector("list",plane_n*plane_n)
row <- 1L
for (a in coordinates) for (b in coordinates) {
  position <- center+a*base_tangent+b*base_cross
  value <- sum(interp_vector(velocity,position)*local_normal)
  plane_detail[[row]] <- data.frame(a=a,b=b,normal_velocity=value)
  row <- row+1L
}
write.table(do.call(rbind,plane_detail),file.path(out,"plane_detail.tsv"),
            sep="\t",row.names=FALSE,quote=FALSE)

velocity_a <- interp_vector(velocity,point_a)
velocity_c <- interp_vector(velocity,point_c)
pressure_a <- interp_scalar(pressure,point_a)
pressure_c <- interp_scalar(pressure,point_c)
pressure_gradient_a <- interp_vector(pressure_gradient,point_a)
pressure_gradient_c <- interp_vector(pressure_gradient,point_c)
branch <- data.frame(
  sample=c(return_a,return_c),
  x=c(point_a[1],point_c[1]),y=c(point_a[2],point_c[2]),z=c(point_a[3],point_c[3]),
  tangent_component=c(sum(velocity_a*base_tangent),sum(velocity_c*base_tangent)),
  cross_component=c(sum(velocity_a*base_cross),sum(velocity_c*base_cross)),
  normal_component=c(sum(velocity_a*local_normal),sum(velocity_c*local_normal)),
  pressure=c(pressure_a,pressure_c),
  pressure_gradient_normal=c(sum(pressure_gradient_a*local_normal),
                             sum(pressure_gradient_c*local_normal)))
write.table(branch,file.path(out,"return_branches.tsv"),sep="\t",row.names=FALSE,quote=FALSE)

path_hash <- strsplit(system2("/usr/bin/shasum",c("-a","256",path_file),stdout=TRUE)," ")[[1]][1]
receipt <- c(
  "PATH 22 LOCAL RETURN FLUX",
  "body=unforced_divergence_free_initial_condition",
  sprintf("resolution=%d",N),
  sprintf("return_samples=%d,%d",return_a,return_c),
  sprintf("normalized_divergence=%.17g",normalized_divergence),
  sprintf("pressure_poisson_relative_residual=%.17g",pressure_poisson_residual),
  sprintf("pressure_min=%.17g",min(pressure)),
  sprintf("pressure_max=%.17g",max(pressure)),
  sprintf("return_separation=%.17g",sqrt(sum(return_chord^2))),
  sprintf("branch_tangent_dot=%.17g",sum(tangent_a*tangent_c)),
  sprintf("frame_determinant=%.17g",frame_det),
  sprintf("local_normal=%.17g,%.17g,%.17g",local_normal[1],local_normal[2],local_normal[3]),
  sprintf("minimum_volume_relative_closure=%.17g",min(volume_summary$relative_closure)),
  sprintf("maximum_volume_relative_closure=%.17g",max(volume_summary$relative_closure)),
  sprintf("largest_plane_peak_ratio=%.17g",max(plane_summary$peak_ratio)),
  sprintf("largest_return_to_strong_area=%.17g",max(plane_summary$return_to_strong_area)),
  sprintf("maximum_mirror_signed_cosine=%.17g",max(mirror_summary$best_signed_cosine)),
  sprintf("maximum_mirror_absolute_cosine=%.17g",max(mirror_summary$best_absolute_cosine)),
  sprintf("minimum_mirrored_peak_distance=%.17g",min(mirror_summary$mirrored_peak_distance)),
  sprintf("maximum_pressure_face_correlation=%.17g",max(pressure_summary$pearson_correlation)),
  sprintf("minimum_pressure_face_correlation=%.17g",min(pressure_summary$pearson_correlation)),
  sprintf("maximum_absolute_pressure_face_correlation=%.17g",max(abs(pressure_summary$pearson_correlation))),
  sprintf("maximum_absolute_normal_pressure_force=%.17g",max(abs(pressure_summary$normal_pressure_force))),
  sprintf("return_branch_pressure_difference=%.17g",pressure_c-pressure_a),
  sprintf("return_branch_pressure_gradient_product=%.17g",
          sum(pressure_gradient_a*local_normal)*sum(pressure_gradient_c*local_normal)),
  sprintf("path_input_sha256=%s",path_hash),
  "interpretation=descriptive_local_flux_and_leray_pressure_reconstruction")
writeLines(receipt,file.path(out,"receipt.txt"))
cat(paste(receipt,collapse="\n"),"\n")
