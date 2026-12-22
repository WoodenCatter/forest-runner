extends RefCounted

const PETS := {
	"chicken": {"name": "飞行小鸡", "price": 1000, "size": 0.91, "flap": 13.8, "arc": 0.88},
	"moth": {"name": "灯笼蛾", "price": 1800, "size": 0.88, "flap": 10.2, "arc": 0.75},
	"owl": {"name": "夜羽鸮", "price": 3600, "size": 0.90, "flap": 6.4, "arc": 0.69},
	"dragon": {"name": "火花幼龙", "price": 10000, "size": 0.83, "flap": 8.2, "arc": 0.73},
	"ray": {"name": "星纹鳐", "price": 10000, "size": 0.84, "flap": 4.4, "arc": 0.42},
}


static func label(id: String) -> String:
	return PETS[id].name if PETS.has(id) else "不带宠物"
