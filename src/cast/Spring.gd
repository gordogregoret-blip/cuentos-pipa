class_name Spring
extends RefCounted
## Resorte amortiguado (semi-implícito): sigue a `target` con un poco de
## retraso y un rebote chico. Lo usan las piezas que se doblan (BendPart).

var stiffness := 60.0
var damping := 9.0
var value := 0.0
var velocity := 0.0


func step(target: float, dt: float) -> float:
	velocity += (stiffness * (target - value) - damping * velocity) * dt
	value += velocity * dt
	return value


func reset() -> void:
	value = 0.0
	velocity = 0.0
