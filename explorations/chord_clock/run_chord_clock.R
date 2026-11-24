#!/usr/bin/env Rscript

options(digits=17)
started <- proc.time()[["elapsed"]]

script_arg <- grep("^--file=", commandArgs(), value=TRUE)[1]
here <- normalizePath(dirname(sub("^--file=", "", script_arg)))
repo <- normalizePath(file.path(here, "..", ".."))
workbench <- normalizePath(file.path(repo, ".."))
out <- file.path(here, "output")
planes_out <- file.path(out, "planes")
dir.create(planes_out, recursive=TRUE, showWarnings=FALSE)

path_file <- file.path(workbench, "riemann-green-spiral", "data", "riemann_paths.tsv")
expected_path_hash <- "164b3e3879b9fd4f1d0710aa23843c7394916a508093b77b1f01d6cd713cd288"
path_hash <- strsplit(system2("/usr/bin/shasum", c("-a","256",path_file), stdout=TRUE), " ")[[1]][1]
stopifnot(identical(path_hash, expected_path_hash))

N <- 64L
box <- 2*pi
dx <- box/N
nu <- 0.01
sigma <- 0.18
target_energy <- 1.0
max_dt <- 0.005
outputs <- seq(0, 0.5, by=0.0025)
section_n <- 51L
section_limit <- 0.8
annulus_n <- 128L
annulus_radius <- 0.22
tail_limit <- 0.005
kcut <- N/3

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

field_arrays <- function(uh) {
  u <- lapply(uh, ifftn)
  wh <- list(1i*(ky*uh[[3]]-kz*uh[[2]]),
             1i*(kz*uh[[1]]-kx*uh[[3]]),
             1i*(kx*uh[[2]]-ky*uh[[1]]))
  w <- lapply(wh, ifftn)
  omega <- sqrt(w[[1]]^2+w[[2]]^2+w[[3]]^2)
  list(u=u, wh=wh, w=w, omega=omega)
}

rhs <- function(uh) {
  fields <- field_arrays(uh)
  u <- fields$u
  w <- fields$w
  rot <- list(u[[2]]*w[[3]]-u[[3]]*w[[2]],
              u[[3]]*w[[1]]-u[[1]]*w[[3]],
              u[[1]]*w[[2]]-u[[2]]*w[[1]])
  nh <- project(lapply(rot, function(x) fftn(x)*mask))
  list(value=lapply(1:3, function(j) nh[[j]]-nu*k2*uh[[j]]),
       u=u, max_speed=max(sqrt(u[[1]]^2+u[[2]]^2+u[[3]]^2)))
}

advance_with_center <- function(uh, center_wrapped, center_unwrapped, dt, k1) {
  velocity_1 <- interp_vector(k1$u, center_wrapped)
  midpoint_field <- project(lapply(1:3, function(j) uh[[j]] + 0.5*dt*k1$value[[j]]))
  midpoint_center <- (center_wrapped + 0.5*dt*velocity_1) %% box
  k2r <- rhs(midpoint_field)
  velocity_2 <- interp_vector(k2r$u, midpoint_center)
  next_unwrapped <- center_unwrapped + dt*velocity_2
  next_wrapped <- next_unwrapped %% box
  next_field <- project(lapply(1:3, function(j) uh[[j]] + dt*k2r$value[[j]]))
  list(uh=next_field, center=next_wrapped, center_unwrapped=next_unwrapped)
}

state_metrics <- function(uh) {
  spec <- Mod(uh[[1]])^2+Mod(uh[[2]])^2+Mod(uh[[3]])^2
  total <- sum(spec)
  divh <- 1i*(kx*uh[[1]]+ky*uh[[2]]+kz*uh[[3]])
  gradrms <- sqrt(sum(k2*spec)/N^6)
  c(energy=0.5*total/N^6,
    normalized_divergence=sqrt(sum(Mod(divh)^2)/N^6)/max(gradrms,1e-30),
    tail_fraction=sum(spec[mask & sqrt(k2)>=0.8*kcut])/total)
}

transport_frame <- function(tangent_now, prior_n1=NULL, prior_n2=NULL) {
  if (is.null(prior_n1)) {
    reference <- diag(3)[which.min(abs(tangent_now)),]
    n1 <- reference-sum(reference*tangent_now)*tangent_now
  } else {
    n1 <- prior_n1-sum(prior_n1*tangent_now)*tangent_now
    if (sqrt(sum(n1*n1)) < 1e-10) {
      n1 <- prior_n2-sum(prior_n2*tangent_now)*tangent_now
    }
    if (sqrt(sum(n1*n1)) < 1e-10) {
      reference <- diag(3)[which.min(abs(tangent_now)),]
      n1 <- reference-sum(reference*tangent_now)*tangent_now
    }
  }
  n1 <- unit3(n1)
  n2 <- unit3(cross3(tangent_now,n1))
  list(n1=n1,n2=n2)
}

a_values <- seq(-section_limit, section_limit, length.out=section_n)
b_values <- seq(-section_limit, section_limit, length.out=section_n)
da <- a_values[2]-a_values[1]
plane_coordinates <- expand.grid(a=a_values,b=b_values)
annulus_theta <- 2*pi*(0:(annulus_n-1))/annulus_n

sample_section <- function(omega, center, n1, n2) {
  values <- numeric(nrow(plane_coordinates))
  for (index in seq_len(nrow(plane_coordinates))) {
    position <- center + plane_coordinates$a[index]*n1 + plane_coordinates$b[index]*n2
    values[index] <- interp_scalar(omega, position)
  }
  values
}

sample_annulus <- function(omega, center, n1, n2) {
  values <- numeric(annulus_n)
  for (index in seq_len(annulus_n)) {
    position <- center + annulus_radius*(cos(annulus_theta[index])*n1 + sin(annulus_theta[index])*n2)
    values[index] <- interp_scalar(omega, position)
  }
  values
}

section_summary <- function(values, q0=NULL) {
  total <- sum(values)
  q <- values/total
  centroid_a <- sum(q*plane_coordinates$a)
  centroid_b <- sum(q*plane_coordinates$b)
  ca <- plane_coordinates$a-centroid_a
  cb <- plane_coordinates$b-centroid_b
  covariance <- matrix(c(sum(q*ca*ca),sum(q*ca*cb),sum(q*ca*cb),sum(q*cb*cb)),2,2)
  eigenvalues <- sort(pmax(eigen(covariance,symmetric=TRUE,only.values=TRUE)$values,0),decreasing=TRUE)
  distance <- if (is.null(q0)) 0 else sqrt(sum((q-q0)^2))/sqrt(sum(q0^2))
  cosine <- if (is.null(q0)) 1 else sum(q*q0)/sqrt(sum(q*q)*sum(q0*q0))
  list(q=q,distance=distance,cosine=cosine,amplitude=total*da*da,
       peak=max(values),centroid_a=centroid_a,centroid_b=centroid_b,
       width_major=sqrt(eigenvalues[1]),width_minor=sqrt(eigenvalues[2]))
}

annulus_summary <- function(profile, profile0=NULL) {
  norm <- sqrt(sum(profile*profile))
  if (is.null(profile0)) {
    cosine <- 1
    amplitude_ratio <- 1
  } else {
    norm0 <- sqrt(sum(profile0*profile0))
    cosine <- sum(profile*profile0)/(norm*norm0)
    amplitude_ratio <- norm/norm0
  }
  c(cosine=cosine,amplitude_ratio=amplitude_ratio,
    retention=max(0,cosine)*min(1,amplitude_ratio))
}

uh <- construct(primary_score)
center_wrapped <- as.numeric(curve(L/2)) %% box
center_unwrapped <- as.numeric(curve(L/2))
t <- 0
metric_rows <- vector("list",length(outputs))
frame_rows <- vector("list",length(outputs))
sections <- vector("list",length(outputs))
annular_rows <- vector("list",length(outputs))
q0 <- NULL
profile0 <- NULL
tangent0 <- NULL
prior_n1 <- NULL
prior_n2 <- NULL
initial_section_amplitude <- NULL
initial_width_major <- NULL
initial_width_minor <- NULL

for (oi in seq_along(outputs)) {
  goal <- outputs[oi]
  while (t < goal-1e-13) {
    k1 <- rhs(uh)
    dt <- min(max_dt, 0.25*dx/max(k1$max_speed,1e-30), goal-t)
    step <- advance_with_center(uh,center_wrapped,center_unwrapped,dt,k1)
    uh <- step$uh
    center_wrapped <- step$center
    center_unwrapped <- step$center_unwrapped
    t <- t+dt
  }

  fields <- field_arrays(uh)
  local_vorticity <- interp_vector(fields$w,center_wrapped)
  local_vorticity_magnitude <- sqrt(sum(local_vorticity*local_vorticity))
  stopifnot(is.finite(local_vorticity_magnitude),local_vorticity_magnitude>1e-12)
  tangent_now <- local_vorticity/local_vorticity_magnitude
  if (is.null(tangent0)) tangent0 <- tangent_now
  frame <- transport_frame(tangent_now,prior_n1,prior_n2)
  n1 <- frame$n1
  n2 <- frame$n2
  section <- sample_section(fields$omega,center_wrapped,n1,n2)
  summary <- section_summary(section,q0)
  if (is.null(q0)) {
    q0 <- summary$q
    initial_section_amplitude <- summary$amplitude
    initial_width_major <- summary$width_major
    initial_width_minor <- summary$width_minor
  }
  profile <- sample_annulus(fields$omega,center_wrapped,n1,n2)
  ann <- annulus_summary(profile,profile0)
  if (is.null(profile0)) profile0 <- profile
  state <- state_metrics(uh)

  normal1_prior_overlap <- if (is.null(prior_n1)) 1 else sum(n1*prior_n1)
  normal2_prior_overlap <- if (is.null(prior_n2)) 1 else sum(n2*prior_n2)
  frame_det <- det(cbind(tangent_now,n1,n2))
  tangent_orientation <- sum(tangent_now*tangent0)

  metric_rows[[oi]] <- data.frame(
    output_id=oi,time=goal,
    center_x=center_wrapped[1],center_y=center_wrapped[2],center_z=center_wrapped[3],
    center_unwrapped_x=center_unwrapped[1],center_unwrapped_y=center_unwrapped[2],center_unwrapped_z=center_unwrapped[3],
    energy=state["energy"],normalized_divergence=state["normalized_divergence"],
    spectral_tail_fraction=state["tail_fraction"],local_vorticity_magnitude=local_vorticity_magnitude,
    tangent_orientation=tangent_orientation,section_shape_distance=summary$distance,
    section_shape_cosine=summary$cosine,section_amplitude=summary$amplitude,
    section_amplitude_ratio=summary$amplitude/initial_section_amplitude,
    section_peak=summary$peak,centroid_a=summary$centroid_a,centroid_b=summary$centroid_b,
    width_major=summary$width_major,width_minor=summary$width_minor,
    width_major_ratio=summary$width_major/initial_width_major,
    width_minor_ratio=summary$width_minor/initial_width_minor,
    annular_cosine=ann["cosine"],annular_amplitude_ratio=ann["amplitude_ratio"],
    annular_retention=ann["retention"],frame_det=frame_det,
    normal1_prior_overlap=normal1_prior_overlap,normal2_prior_overlap=normal2_prior_overlap
  )
  frame_rows[[oi]] <- data.frame(
    output_id=oi,time=goal,
    tangent_x=tangent_now[1],tangent_y=tangent_now[2],tangent_z=tangent_now[3],
    normal1_x=n1[1],normal1_y=n1[2],normal1_z=n1[3],
    normal2_x=n2[1],normal2_y=n2[2],normal2_z=n2[3],
    tangent_orientation=tangent_orientation,frame_det=frame_det,
    normal1_prior_overlap=normal1_prior_overlap,normal2_prior_overlap=normal2_prior_overlap
  )
  sections[[oi]] <- section
  annular_rows[[oi]] <- data.frame(output_id=oi,time=goal,angle=annulus_theta,
                                   vorticity=profile,normalized_to_t0_l2=profile/sqrt(sum(profile0*profile0)))
  prior_n1 <- n1
  prior_n2 <- n2
}

metrics <- do.call(rbind,metric_rows)
frames <- do.call(rbind,frame_rows)
annular <- do.call(rbind,annular_rows)

negative_indices <- which(metrics$tangent_orientation < 0)
event_index <- NA_integer_
if (length(negative_indices)>0) {
  first_negative <- negative_indices[1]
  if (first_negative < nrow(metrics)-1) {
    for (i in seq(max(2,first_negative+1),nrow(metrics)-1)) {
      if (metrics$tangent_orientation[i] > 0 &&
          metrics$section_shape_distance[i] < metrics$section_shape_distance[i-1] &&
          metrics$section_shape_distance[i] <= metrics$section_shape_distance[i+1]) {
        event_index <- i
        break
      }
    }
  }
}
metrics$event <- FALSE
if (!is.na(event_index)) metrics$event[event_index] <- TRUE

write.table(metrics,file.path(out,"metrics.tsv"),sep="\t",row.names=FALSE,quote=FALSE)
write.table(frames,file.path(out,"frames.tsv"),sep="\t",row.names=FALSE,quote=FALSE)
write.table(annular,file.path(out,"annular_profiles.tsv"),sep="\t",row.names=FALSE,quote=FALSE)

write_plane <- function(path,index,label) {
  table <- data.frame(a=plane_coordinates$a,b=plane_coordinates$b,
                      vorticity=sections[[index]],normalized_density=sections[[index]]/sum(sections[[index]]),
                      label=label,time=metrics$time[index])
  write.table(table,path,sep="\t",row.names=FALSE,quote=FALSE)
}
write_plane(file.path(planes_out,"t0.tsv"),1,"t0")
if (is.na(event_index)) {
  writeLines("a\tb\tvorticity\tnormalized_density\tlabel\ttime",file.path(planes_out,"candidate_return.tsv"))
} else {
  write_plane(file.path(planes_out,"candidate_return.tsv"),event_index,"candidate_return")
}

runtime_seconds <- proc.time()[["elapsed"]]-started
event_time <- if (is.na(event_index)) "none" else sprintf("%.17g",metrics$time[event_index])
continuum_status <- if (max(metrics$spectral_tail_fraction)>tail_limit) "unresolved_for_continuum" else "tail_gate_passed"
receipt <- c(
  "PATH 22 CHORD-CLOCK N64 PILOT",
  "date=2026-11-24",
  "branch=explore/chord-clock-20261124",
  sprintf("resolution=%d",N),
  sprintf("viscosity=%.17g",nu),
  "body_force=identically_zero",
  sprintf("output_spacing=%.17g",outputs[2]-outputs[1]),
  sprintf("output_count=%d",length(outputs)),
  sprintf("section_grid=%dx%d",section_n,section_n),
  sprintf("section_extent=%.17g",section_limit),
  sprintf("annulus_samples=%d",annulus_n),
  sprintf("annulus_radius=%.17g",annulus_radius),
  sprintf("first_negative_time=%s",if(length(negative_indices)==0) "none" else sprintf("%.17g",metrics$time[negative_indices[1]])),
  sprintf("candidate_event_time=%s",event_time),
  sprintf("candidate_event_index=%s",if(is.na(event_index)) "none" else as.character(event_index)),
  sprintf("candidate_distance=%s",if(is.na(event_index)) "none" else sprintf("%.17g",metrics$section_shape_distance[event_index])),
  sprintf("candidate_cosine=%s",if(is.na(event_index)) "none" else sprintf("%.17g",metrics$section_shape_cosine[event_index])),
  sprintf("candidate_orientation=%s",if(is.na(event_index)) "none" else sprintf("%.17g",metrics$tangent_orientation[event_index])),
  sprintf("candidate_amplitude_ratio=%s",if(is.na(event_index)) "none" else sprintf("%.17g",metrics$section_amplitude_ratio[event_index])),
  sprintf("candidate_width_major_ratio=%s",if(is.na(event_index)) "none" else sprintf("%.17g",metrics$width_major_ratio[event_index])),
  sprintf("candidate_width_minor_ratio=%s",if(is.na(event_index)) "none" else sprintf("%.17g",metrics$width_minor_ratio[event_index])),
  sprintf("candidate_annular_retention=%s",if(is.na(event_index)) "none" else sprintf("%.17g",metrics$annular_retention[event_index])),
  sprintf("initial_tail_fraction=%.17g",metrics$spectral_tail_fraction[1]),
  sprintf("maximum_tail_fraction=%.17g",max(metrics$spectral_tail_fraction)),
  sprintf("tail_gate=%.17g",tail_limit),
  sprintf("continuum_status=%s",continuum_status),
  sprintf("minimum_energy=%.17g",min(metrics$energy)),
  sprintf("maximum_normalized_divergence=%.17g",max(metrics$normalized_divergence)),
  sprintf("minimum_frame_determinant=%.17g",min(metrics$frame_det)),
  sprintf("minimum_prior_normal_overlap=%.17g",min(metrics$normal1_prior_overlap)),
  sprintf("runtime_seconds=%.17g",runtime_seconds),
  sprintf("path_input_sha256=%s",path_hash)
)
writeLines(receipt,file.path(out,"receipt.txt"))
cat(paste(receipt,collapse="\n"),"\n")

