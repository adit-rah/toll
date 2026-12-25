# Writes sky.json: where an astronomy library says the moon, the sun and a few stars are, on 400
# random moments and places. Run here: uv run --with ephem python make-sky.py
import ephem, random, math, json, datetime as D
random.seed(20261225)
CITIES=[(43.65,-79.38),(49.28,-123.12),(40.71,-74.01),(64.14,-21.94),(69.65,18.96),(51.51,-0.13),(35.68,139.69),(-33.87,151.21),(-54.8,-68.3),(1.35,103.82),(19.08,72.88),(-1.29,36.82),(61.22,-149.9),(21.31,-157.86),(-41.29,174.78)]
STARS={'Sirius':(6.752,-16.72),'Vega':(18.616,38.78),'Betelgeuse':(5.919,7.41),'Polaris':(2.530,89.26),'Canopus':(6.399,-52.70),'Antares':(16.490,-26.43),'Capella':(5.278,46.0),'Fomalhaut':(22.961,-29.62)}
rows=[]
for i in range(400):
    lat,lon=CITIES[i%len(CITIES)] if i%2==0 else (random.uniform(-66,70),random.uniform(-180,180))
    t=D.datetime(2025,1,1,tzinfo=D.timezone.utc)+D.timedelta(seconds=random.uniform(0,6*365.25*86400))
    o=ephem.Observer();o.lat,o.lon=math.radians(lat),math.radians(lon);o.date=t.replace(tzinfo=None);o.pressure=0
    m=ephem.Moon(o);s=ephem.Sun(o)
    # tilt: direction of the sun from the moon, anticlockwise from straight up, on the sky as seen
    a1,z1,a2,z2=float(m.alt),float(m.az),float(s.alt),float(s.az)
    dz=z2-z1
    x=math.cos(a2)*math.sin(dz)                       # towards growing azimuth: to the right
    y=math.cos(a1)*math.sin(a2)-math.sin(a1)*math.cos(a2)*math.cos(dz)   # up
    tilt=math.degrees(math.atan2(-x,y))%360
    name=random.choice(list(STARS))
    st=ephem.star(name,o);st.compute(o)
    rows.append([round(t.timestamp()),round(lat,3),round(lon,3),round(m.phase/100,4),round(math.degrees(a1),3),round(math.degrees(z1),3),round(tilt,2),*STARS[name],round(math.degrees(st.alt),3),round(math.degrees(st.az),3)])
json.dump(rows,open('sky.json','w'),separators=(',',':'))
