extends SceneTree

func _initialize():
    var paths=OS.get_cmdline_user_args()
    var sheet=Image.create(960,810,false,Image.FORMAT_RGB8)
    var row=0
    for id in ["room","dialog","near"]:
        var images=[]
        for col in range(2):
            var im=Image.load_from_file(paths[col].path_join(id+".png"))
            if im==null or im.get_size()!=Vector2i(1280,720):
                push_error("Expected 1280x720: "+id)
                quit(1)
                return
            im.convert(Image.FORMAT_RGB8)
            im.resize(480,270,Image.INTERPOLATE_BILINEAR)
            sheet.blit_rect(im,Rect2i(0,0,480,270),Vector2i(col*480,row*270))
            images.append(im.get_data())
        var delta=0
        for i in images[0].size():
            delta+=absi(images[0][i]-images[1][i])
        print("Δ %s  %.3f%%" % [id,100.0*delta/(255.0*images[0].size())])
        row+=1
    if sheet.save_png(paths[1].path_join("compare.png"))!=OK:
        quit(1)
        return
    print("COMPARE OK")
    quit()
