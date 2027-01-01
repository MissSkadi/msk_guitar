Config = {
    debug = false,
    editPosition = false, -- guitarpos and guitargizmo
    item = 'guitar',
    distance = 25.0,
    volume = 0.30,
    model = 'p_guitar01x',
    bone = 'SKEL_SPINE3',
    poses = {
        male = {
            offset = vector3(-0.113, 0.196, -0.409),
            rotation = vector3(18.5, -8.4, -177.3),
        },
        female = {
            offset = vector3(-0.073, 0.257, -0.409),
            rotation = vector3(5.1, -15.3, -176.1),
        },
    },
    clip = 'guitar_med_doubstrum_-1_0_+1_01',
    -- Add tracks here. See README.md for an example.
    songs = {}
}