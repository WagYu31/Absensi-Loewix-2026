<?php

namespace App\Http\Controllers\AppTeknisi\Pelaksanaan;

use Carbon\Carbon;
use Illuminate\Http\Request;
use App\Models\Teknisi\Teknisi;
use App\Models\Kegiatan\Kegiatan;
use App\Http\Controllers\Controller;
use Illuminate\Support\Facades\Storage;
use App\Models\AppTeknisi\Pelaksanaan\PelaksanaanKegiatan;
use App\Http\Resources\AppTeknisi\Pelaksanaan\PelaksanaanKegiatanResource;
use App\Models\Kegiatan\TimKegiatan\TimKegiatan;

class PelaksanaanController extends Controller
{
    public function pelaksanaan(Request $request)
{
    $validated = $request->validate([
        'kegiatan_id' => 'required',
        'teknisi_id' => 'required',
        'latitude' => 'required|numeric',
        'longitude' => 'required|numeric',
        'accuracy' => 'nullable|numeric', // GPS accuracy dalam meter
        'is_mock' => 'nullable|boolean' // Flag dari mobile app
    ]);

    $dateTime = Carbon::now('Asia/Jakarta');

    try {
        // ✅ TAMBAHKAN: Ambil data kegiatan untuk mendapatkan lokasi tujuan
        $kegiatan = Kegiatan::findOrFail($request->kegiatan_id);

        // ✅ TAMBAHKAN: Validasi fake GPS
        $fakeGpsCheck = $this->detectFakeGPS($request);
        if ($fakeGpsCheck['is_suspicious']) {
            \Log::warning('Suspicious GPS detected', [
                'teknisi_id' => $request->teknisi_id,
                'kegiatan_id' => $request->kegiatan_id,
                'reason' => $fakeGpsCheck['reason'],
                'location' => [$request->latitude, $request->longitude]
            ]);

            return response()->json([
                'message' => 'Lokasi GPS terdeteksi tidak valid. ' . $fakeGpsCheck['reason'],
                'code' => 'FAKE_GPS_DETECTED'
            ], 403);
        }

        // ✅ TAMBAHKAN: Validasi radius lokasi
        if (!$this->isWithinRadius(
            $request->latitude,
            $request->longitude,
            $kegiatan->lat,
            $kegiatan->lon,
            $kegiatan->rad
        )) {
            return response()->json([
                'message' => 'Anda berada di luar radius lokasi kerja. Jarak maksimal: ' . $kegiatan->rad . ' meter',
                'data' => [
                    'user_location' => [
                        'lat' => $request->latitude,
                        'lon' => $request->longitude
                    ],
                    'task_location' => [
                        'lat' => $kegiatan->lat,
                        'lon' => $kegiatan->lon,
                        'radius' => $kegiatan->rad
                    ]
                ]
            ], 403); // Forbidden
        }

        // Cek apakah kegiatan sudah dimulai
        $existing = PelaksanaanKegiatan::where('kegiatan_id', $request->kegiatan_id)
            ->where('teknisi_id', $request->teknisi_id)
            ->where('status', 'berjalan')
            ->first();

        if ($existing) {
            return response()->json([
                'message' => 'Kegiatan ini sudah dimulai dan tidak bisa dimulai lagi. Silahkan refresh kegiatan!',
                'data' => new PelaksanaanKegiatanResource($existing)
            ], 409);
        }

        $data = $request->all();
        $data['status'] = 'berjalan';
        $data['waktu_mulai'] = $dateTime;
        $data['kode'] = $kegiatan->kode;

        $Kegiatan = PelaksanaanKegiatan::create($data);

        if (!in_array($kegiatan->status, ['Lanjut Nanti', 'selesai'])) {
            $kegiatan->update(['status' => 'berjalan']);
        }

        $absensiSync = $this->syncAbsensiLoewix(
            'masuk',
            $request->teknisi_id,
            $kegiatan,
            $request->latitude,
            $request->longitude,
            $dateTime
        );

        return response()->json([
            'message' => 'Pelaksanaan kegiatan berhasil ditambahkan',
            'data' => new PelaksanaanKegiatanResource($Kegiatan),
            'absensi_sync' => $absensiSync,
        ], 201);
    } catch (\Throwable $e) {
            error_log("CLOCKIN_ERR: " . $e->getMessage());
        return response()->json([
            'message' => 'Terjadi kesalahan saat menambahkan data Kegiatan',
            'error' => $e->getMessage()
        ], 500);
    }
}

public function clockOut(Request $request)
{
    $validated = $request->validate([
        'kegiatan_id' => 'required',
        'teknisi_id' => 'required',
        'latitude_s' => 'required|numeric',
        'longitude_s' => 'required|numeric',
        'accuracy' => 'nullable|numeric',
        'is_mock' => 'nullable|boolean'
    ]);

    $dateTime = Carbon::now('Asia/Jakarta');
    $data = $request->all();

    $checkKegiatan = PelaksanaanKegiatan::where('kegiatan_id', $request->kegiatan_id)
        ->where('teknisi_id', $request->teknisi_id)
        ->orderBy('id', 'desc')
        ->first();

    if (!$checkKegiatan) {
        return response()->json([
            'message' => 'Pelaksanaan kegiatan tidak ditemukan.',
        ], 404);
    }

    // ✅ TAMBAHKAN: Ambil data kegiatan untuk validasi radius
    $kegiatan = Kegiatan::findOrFail($request->kegiatan_id);

    // ✅ TAMBAHKAN: Validasi fake GPS untuk clock out
    $fakeGpsCheck = $this->detectFakeGPS($request, 'clockout');
    if ($fakeGpsCheck['is_suspicious']) {
        \Log::warning('Suspicious GPS detected on clockout', [
            'teknisi_id' => $request->teknisi_id,
            'kegiatan_id' => $request->kegiatan_id,
            'reason' => $fakeGpsCheck['reason'],
            'location' => [$request->latitude_s, $request->longitude_s]
        ]);

        return response()->json([
            'message' => 'Lokasi GPS terdeteksi tidak valid. ' . $fakeGpsCheck['reason'],
            'code' => 'FAKE_GPS_DETECTED'
        ], 403);
    }

    // ✅ TAMBAHKAN: Validasi radius lokasi saat clock out
    if (!$this->isWithinRadius(
        $request->latitude_s,
        $request->longitude_s,
        $kegiatan->lat,
        $kegiatan->lon,
        $kegiatan->rad
    )) {
        return response()->json([
            'message' => 'Anda berada di luar radius lokasi kerja. Jarak maksimal: ' . $kegiatan->rad . ' meter',
            'data' => [
                'user_location' => [
                    'lat' => $request->latitude_s,
                    'lon' => $request->longitude_s
                ],
                'task_location' => [
                    'lat' => $kegiatan->lat,
                    'lon' => $kegiatan->lon,
                    'radius' => $kegiatan->rad
                ]
            ]
        ], 403); // Forbidden
    }

    // Validasi: hanya bisa clock out jika status masih 'berjalan'
    if ($checkKegiatan->status !== 'berjalan') {
        return response()->json([
            'message' => 'Kegiatan ini tidak dalam status berjalan atau sudah selesai. Silahkan refresh halaman kegiatan!',
            'data' => new PelaksanaanKegiatanResource($checkKegiatan)
        ], 409);
    }

    $data['status'] = 'menunggu laporan';
    $data['waktu_selesai'] = $dateTime;

    $checkKegiatan->update($data);

    if ($kegiatan->status !== 'Lanjut Nanti') {
        $kegiatan->update(['status' => 'selesai']);
    }

    $absensiSync = $this->syncAbsensiLoewix(
        'pulang',
        $request->teknisi_id,
        $kegiatan,
        $request->latitude_s,
        $request->longitude_s,
        $dateTime
    );

    return response()->json([
        'message' => 'Pelaksanaan kegiatan berhasil diselesaikan',
        'data' => new PelaksanaanKegiatanResource($checkKegiatan),
        'absensi_sync' => $absensiSync,
    ], 201);
}

// ✅ TAMBAHKAN: Helper function untuk mendeteksi fake GPS
private function detectFakeGPS($request, $type = 'pelaksanaan')
{
    $suspicious = [
        'is_suspicious' => false,
        'reason' => ''
    ];

    // 1. Cek flag is_mock dari aplikasi mobile
    if ($request->has('is_mock') && $request->is_mock === true) {
        $suspicious['is_suspicious'] = true;
        $suspicious['reason'] = 'Mock location terdeteksi dari perangkat';
        return $suspicious;
    }

    // 2. Cek GPS accuracy (akurasi terlalu sempurna mencurigakan)
    if ($request->has('accuracy')) {
        $accuracy = $request->accuracy;

        // Akurasi < 5 meter sangat mencurigakan (fake GPS biasanya terlalu akurat)
        if ($accuracy < 0) { // Akurasi < 5m dinonaktifkan
            $suspicious['is_suspicious'] = true;
            $suspicious['reason'] = 'Akurasi GPS terlalu sempurna (< 5m)';
            return $suspicious;
        }

        // Akurasi > 100 meter terlalu buruk
        if ($accuracy > 100) {
            $suspicious['is_suspicious'] = true;
            $suspicious['reason'] = 'Akurasi GPS terlalu rendah (> 100m)';
            return $suspicious;
        }
    }

    // 3. Cek koordinat yang sama persis dengan tugas sebelumnya
    $lat = $type === 'pelaksanaan' ? $request->latitude : $request->latitude_s;
    $lon = $type === 'pelaksanaan' ? $request->longitude : $request->longitude_s;

    $recentLocation = PelaksanaanKegiatan::where('teknisi_id', $request->teknisi_id)
        ->where('kegiatan_id', '!=', $request->kegiatan_id)
        ->whereNotNull('latitude')
        ->whereNotNull('longitude')
        ->orderBy('created_at', 'desc')
        ->first();

    if ($recentLocation) {
        $recentLat = $type === 'pelaksanaan' ? $recentLocation->latitude : $recentLocation->latitude_s;
        $recentLon = $type === 'pelaksanaan' ? $recentLocation->longitude : $recentLocation->longitude_s;

        // Koordinat sama persis mencurigakan (hingga 6 desimal)
        if (false && $recentLat && $recentLon && // Dinonaktifkan
            round($lat, 6) == round($recentLat, 6) &&
            round($lon, 6) == round($recentLon, 6)) {
            $suspicious['is_suspicious'] = true;
            $suspicious['reason'] = 'Koordinat identik dengan lokasi sebelumnya';
            return $suspicious;
        }
    }

    // 4. Cek koordinat 0,0 (koordinat default fake GPS)
    if ($lat == 0 && $lon == 0) {
        $suspicious['is_suspicious'] = true;
        $suspicious['reason'] = 'Koordinat tidak valid (0,0)';
        return $suspicious;
    }

    return $suspicious;
}

// ✅ TAMBAHKAN: Helper function untuk menghitung jarak
private function isWithinRadius($userLat, $userLon, $taskLat, $taskLon, $radius)
{
    // Validasi input
    if (is_null($userLat) || is_null($userLon) || is_null($taskLat) || is_null($taskLon) || is_null($radius)) {
        return false;
    }

    // Hitung jarak menggunakan Haversine formula
    $earthRadius = 6371000; // dalam meter

    $latFrom = deg2rad($userLat);
    $lonFrom = deg2rad($userLon);
    $latTo = deg2rad($taskLat);
    $lonTo = deg2rad($taskLon);

    $latDelta = $latTo - $latFrom;
    $lonDelta = $lonTo - $lonFrom;

    $angle = 2 * asin(sqrt(pow(sin($latDelta / 2), 2) +
        cos($latFrom) * cos($latTo) * pow(sin($lonDelta / 2), 2)));

    $distance = $angle * $earthRadius;

    // Log untuk monitoring (opsional)
    \Log::info('Location validation', [
        'user_location' => [$userLat, $userLon],
        'task_location' => [$taskLat, $taskLon],
        'distance' => $distance,
        'allowed_radius' => $radius,
        'is_valid' => $distance <= $radius
    ]);

    return $distance <= $radius;
}
    
    public function reportPelaksanaan(Request $request)
    {
        // === BASE64 UPLOAD ===
        if ($request->isJson()) {
            $j = $request->json()->all();
            if (empty($j['kegiatan_id']) || empty($j['teknisi_id']) || empty($j['image_satu'])) {
                return response()->json(['message' => 'Fields missing'], 422);
            }
            try {
                $data = [];
                $data['permasalahan'] = $j['permasalahan'] ?? null;
                $data['solusi'] = $j['solusi'] ?? null;
                $data['keterangan'] = $j['keterangan'] ?? null;

                $decoded = base64_decode($j['image_satu'], true);
                if ($decoded !== false) {
                    $fn = $this->generateRandomString();
                    Storage::disk('public')->put('image/' . $fn . '.jpg', $decoded);
                    $data['image_1'] = $fn . '.jpg';
                }

                // Handle image_dua through image_lima
            $extraImages = ['image_dua' => 'image_2', 'image_tiga' => 'image_3', 'image_empat' => 'image_4', 'image_lima' => 'image_5'];
            foreach ($extraImages as $inputField => $dbField) {
                if (!empty($j[$inputField])) {
                    $decodedExtra = base64_decode($j[$inputField], true);
                    if ($decodedExtra !== false) {
                        $fnExtra = $this->generateRandomString();
                        Storage::disk('public')->put('image/' . $fnExtra . '.jpg', $decodedExtra);
                        $data[$dbField] = $fnExtra . '.jpg';
                    }
                }
            }

            $ck = PelaksanaanKegiatan::where('kegiatan_id', $j['kegiatan_id'])->where('teknisi_id', $j['teknisi_id'])->orderBy('id', 'desc')->first();
                if ($ck) {
                    $alreadyClockedOut = !empty($ck->waktu_selesai) && $ck->waktu_selesai != '0000-00-00 00:00:00';
                    $reportTime = Carbon::now('Asia/Jakarta');
                    $data['status'] = 'selesai';
                    if (!$alreadyClockedOut) {
                        $data['waktu_selesai'] = $reportTime;
                    }
                    $ck->update($data);
                    $uk = Kegiatan::findOrFail($j['kegiatan_id']);
                    if (!empty($j['keterangan_garansi'])) {
                        $uk->update(['keterangan_garansi' => $j['keterangan_garansi'], 'garansi' => true]);
                    }
                    if ($uk->status != 'Lanjut Nanti') {
                        $uk->update(['status' => 'selesai']);
                    }
                    $absensiSync = $this->syncAbsensiLoewix(
                        $alreadyClockedOut ? 'attach_photo' : 'pulang',
                        $j['teknisi_id'],
                        $uk,
                        $ck->latitude_s ?? $ck->latitude ?? $uk->lat,
                        $ck->longitude_s ?? $ck->longitude ?? $uk->lon,
                        $reportTime,
                        $data['image_1'] ?? null
                    );
                    return response()->json([
                        'message' => 'Pelaksanaan kegiatan berhasil diselesaikan',
                        'data' => $ck->fresh(),
                        'absensi_sync' => $absensiSync,
                    ], 201);
                }
                return response()->json(['message' => 'Data tidak ditemukan'], 404);
            } catch (\Throwable $e) {
                return response()->json(['message' => 'Error: ' . $e->getMessage()], 500);
            }
        }
        // === END BASE64 ===





        $validated = $request->validate([
            'kegiatan_id' => 'required',
            'teknisi_id' => 'required',
            'image_satu' => 'required|file'
        ]);

        $dateTime = Carbon::now('Asia/Jakarta');

        try {
            $data = $request->all();
            if ($request->image_satu) {
                $fileName = $this->generateRandomString();
                $extension = $request->image_satu->extension();

                $uploadFile = Storage::disk('public')->putFileAs('image', $request->image_satu, $fileName . '.' . $extension);
                $data['image_1'] = $fileName . '.' . $extension;
                if ($uploadFile) {

                    if ($request->record) {
                        $recordName = $this->generateRandomString();
                        $recordExtension = $request->record->extension();

                        $uploadFile = Storage::disk('public')->putFileAs('record', $request->record, $recordName . '.' . $recordExtension);
                        $data['record'] = $recordName . '.' . $recordExtension;
                    }

                    if ($request->image_dua) {
                        $fileName1 = $this->generateRandomString();
                        $extension1 = $request->image_dua->extension();

                        $uploadFile1 = Storage::disk('public')->putFileAs('image', $request->image_dua, $fileName1 . '.' . $extension1);
                        $data['image_2'] = $fileName1 . '.' . $extension1;
                    }

                    if ($request->image_tiga) {
                        $fileName2 = $this->generateRandomString();
                        $extension2 = $request->image_tiga->extension();

                        $uploadFile2 = Storage::disk('public')->putFileAs('image', $request->image_tiga, $fileName2 . '.' . $extension2);
                        $data['image_3'] = $fileName2 . '.' . $extension2;
                    }

                    if ($request->image_empat) {
                        $fileName3 = $this->generateRandomString();
                        $extension3 = $request->image_empat->extension();

                        $uploadFile3 = Storage::disk('public')->putFileAs('image', $request->image_empat, $fileName3 . '.' . $extension3);
                        $data['image_4'] = $fileName3 . '.' . $extension3;
                    }

                    if ($request->image_lima) {
                        $fileName4 = $this->generateRandomString();
                        $extension4 = $request->image_lima->extension();

                        $uploadFile4 = Storage::disk('public')->putFileAs('image', $request->image_lima, $fileName4 . '.' . $extension4);
                        $data['image_5'] = $fileName4 . '.' . $extension4;
                    }


                    $checkKegiatan = PelaksanaanKegiatan::where('kegiatan_id', $request->kegiatan_id)
                        ->where('teknisi_id', $request->teknisi_id)->orderBy('id', 'desc')->first();

                    if ($checkKegiatan) {
                        $alreadyClockedOut = !empty($checkKegiatan->waktu_selesai) && $checkKegiatan->waktu_selesai != '0000-00-00 00:00:00';
                        $data['status'] = 'selesai';
                if (!$alreadyClockedOut) {
                    $data['waktu_selesai'] = $dateTime;
                } else {
                    unset($data['waktu_selesai']);
                }

                        $checkKegiatan->update($data);

                        if ($checkKegiatan != null) {
                            $updateKegiatan = Kegiatan::findOrFail($request->kegiatan_id);
                            if (!empty($request->keterangan_garansi)) {
                                $updateKegiatan->update([
                                    'garansi' => 'yes',
                                    'keterangan_garansi' => $request->keterangan_garansi
                                ]);
                            }

                            if($updateKegiatan->status != 'Lanjut Nanti'){
                                $updateKegiatan->update(['status' => 'selesai']);
                            }

                            $absensiSync = $this->syncAbsensiLoewix(
                                $alreadyClockedOut ? 'attach_photo' : 'pulang',
                                $request->teknisi_id,
                                $updateKegiatan,
                                $checkKegiatan->latitude_s ?? $checkKegiatan->latitude ?? $updateKegiatan->lat,
                                $checkKegiatan->longitude_s ?? $checkKegiatan->longitude ?? $updateKegiatan->lon,
                                $dateTime,
                                $data['image_1'] ?? null
                            );
                            
                            return response()->json([
                                'message' => 'Pelaksanaan kegiatan berhasil diselesaikan',
                                'data' => new PelaksanaanKegiatanResource($checkKegiatan),
                                'absensi_sync' => $absensiSync,
                            ], 201);
                        } else {
                            return response()->json([
                                'message' => 'Pelaksanaan kegiatan gagal diupdate',

                            ], 401);
                        }
                    }
                } else {
                    return response()->json([
                        'message' => 'Gagal Upload image',
                    ], 500);
                }
            }
        } catch (\Throwable $e) {
            return response()->json([
                'message' => 'Terjadi kesalahan saat menambahkan data Kegiatan',
                'error' => $e->getMessage()
            ], 500);
        }
    }

    
    function reschedule(Request $request, $id)
    {
        $validate = $request->validate([
            'status' => 'required'
        ]);

        try {
            $checkData = TimKegiatan::where('kegiatan_id', $id)->where('teknisi_id', $request->status)->first();

            if ($checkData != null) {
                $checkData->delete();

                if ($checkData) {
                    return response()->json([
                        'message' => 'pembatalan jadwal berhasil'
                    ], 200);
                } else {
                    return response()->json([
                        'message' => 'pembatalan jadwal gagal'
                    ], 400);
                }
            } else {
                return response()->json([
                    'message' => 'data tidak ditemukan'
                ], 400);
            }
        } catch (\Throwable $th) {
            return response()->json([
                'message' => 'something error : ' + $th
            ], 400);
        }
    }

    public function lanjutNanti(Request $request)
    {
        $validated = $request->validate([
            'kegiatan_id' => 'required',
            'teknisi_id' => 'required',
            'jadwal' => 'required',
            'image_satu' => 'required|file',
            'latitude_s' => 'required|numeric',
            'longitude_s' => 'required|numeric'
        ]);

        $dateTime = Carbon::now('Asia/Jakarta');

        try {
            // ✅ TAMBAHKAN: Ambil data kegiatan untuk validasi radius
            $kegiatan = Kegiatan::findOrFail($request->kegiatan_id);

            // ✅ TAMBAHKAN: Validasi fake GPS untuk lanjut nanti
            $fakeGpsCheck = $this->detectFakeGPS($request, 'lanjut_nanti');
            if ($fakeGpsCheck['is_suspicious']) {
                \Log::warning('Suspicious GPS detected on lanjut nanti', [
                    'teknisi_id' => $request->teknisi_id,
                    'kegiatan_id' => $request->kegiatan_id,
                    'reason' => $fakeGpsCheck['reason'],
                    'location' => [$request->latitude_s, $request->longitude_s]
                ]);

                return response()->json([
                    'message' => 'Lokasi GPS terdeteksi tidak valid. ' . $fakeGpsCheck['reason'],
                    'code' => 'FAKE_GPS_DETECTED'
                ], 403);
            }

            // ✅ TAMBAHKAN: Validasi radius lokasi saat lanjut nanti
            if (!$this->isWithinRadius(
                $request->latitude_s,
                $request->longitude_s,
                $kegiatan->lat,
                $kegiatan->lon,
                $kegiatan->rad
            )) {
                return response()->json([
                    'message' => 'Anda berada di luar radius lokasi kerja. Jarak maksimal: ' . $kegiatan->rad . ' meter',
                    'data' => [
                        'user_location' => [
                            'lat' => $request->latitude_s,
                            'lon' => $request->longitude_s
                        ],
                        'task_location' => [
                            'lat' => $kegiatan->lat,
                            'lon' => $kegiatan->lon,
                            'radius' => $kegiatan->rad
                        ]
                    ]
                ], 403); // Forbidden
            }

            $data = $request->all();
            if ($request->image_satu) {
                $fileName = $this->generateRandomString();
                $extension = $request->image_satu->extension();

                $uploadFile = Storage::disk('public')->putFileAs('image', $request->image_satu, $fileName . '.' . $extension);
                $data['image_1'] = $fileName . '.' . $extension;
                if ($uploadFile) {

                    if ($request->image_dua) {
                        $fileName1 = $this->generateRandomString();
                        $extension1 = $request->image_dua->extension();

                        $uploadFile1 = Storage::disk('public')->putFileAs('image', $request->image_dua, $fileName1 . '.' . $extension1);
                        $data['image_2'] = $fileName1 . '.' . $extension1;
                    }

                    if ($request->image_tiga) {
                        $fileName2 = $this->generateRandomString();
                        $extension2 = $request->image_tiga->extension();

                        $uploadFile2 = Storage::disk('public')->putFileAs('image', $request->image_tiga, $fileName2 . '.' . $extension2);
                        $data['image_3'] = $fileName2 . '.' . $extension2;
                    }

                    if ($request->image_empat) {
                        $fileName3 = $this->generateRandomString();
                        $extension3 = $request->image_empat->extension();

                        $uploadFile3 = Storage::disk('public')->putFileAs('image', $request->image_empat, $fileName3 . '.' . $extension3);
                        $data['image_4'] = $fileName3 . '.' . $extension3;
                    }

                    if ($request->image_lima) {
                        $fileName4 = $this->generateRandomString();
                        $extension4 = $request->image_lima->extension();

                        $uploadFile4 = Storage::disk('public')->putFileAs('image', $request->image_lima, $fileName4 . '.' . $extension4);
                        $data['image_5'] = $fileName4 . '.' . $extension4;
                    }

                    $checkKegiatan = PelaksanaanKegiatan::where('kegiatan_id', $request->kegiatan_id)
                        ->where('teknisi_id', $request->teknisi_id)->orderBy('id', 'desc')->first();

                    if ($checkKegiatan) {
                        $data['status'] = 'Lanjut Nanti';
                        $data['waktu_selesai'] = $dateTime;
                        $data['latitude_s'] = $request->latitude_s;
                        $data['longitude_s'] = $request->longitude_s;

                        $checkKegiatan->update($data);

                        if ($checkKegiatan != null) {
                            $updateKegiatan = Kegiatan::findOrFail($request->kegiatan_id);
                            
                            $count = Kegiatan::where('lanjutan_id', $request->kegiatan_id)->count();

                            $tim = TimKegiatan::where('kegiatan_id',$request->kegiatan_id)
                                    ->where('teknisi_id', $request->teknisi_id)->first();

                            if ($updateKegiatan->status == 'Lanjut Nanti' || $count > 0) {
                                // return response()->json(['message' => 'ini dijalankan', 'data' => 'hayyyuk']);

                                if ($tim != null) {
                                    $newKegiatan = Kegiatan::where('lanjutan_id', $request->kegiatan_id)->first();
                                    if ($newKegiatan != null) {
                                        $timNew = $tim->replicate();
                                        $timNew->kegiatan_id = $newKegiatan->id;

                                        $timNew->save();
                                    }
                                }
                            } else {
                                $updateKegiatan->update(['status' => 'Lanjut Nanti']);

                                if ($updateKegiatan != null) {

                                    $createNew = $updateKegiatan->replicate();
                                    $createNew->jadwal = $request->jadwal;
                                    $createNew->status = 'Lanjutan';
                                    $createNew->keterangan = $request->keterangan;
                                    $createNew->lanjutan_id = $request->kegiatan_id;
                                    $createNew->approval = 'no';

                                    $createNew->save();

                                    if ($tim != null) {
                                        $timNew = $tim->replicate();
                                        $timNew->kegiatan_id = $createNew->id;

                                        $timNew->save();
                                    }
                                }
                            }

                            $absensiSync = $this->syncAbsensiLoewix(
                                'pulang',
                                $request->teknisi_id,
                                $updateKegiatan,
                                $request->latitude_s,
                                $request->longitude_s,
                                $dateTime,
                                $data['image_1'] ?? null
                            );

                            return response()->json([
                                'message' => 'Pelaksanaan kegiatan berhasil diselesaikan',
                                'data' => new PelaksanaanKegiatanResource($checkKegiatan),
                                'absensi_sync' => $absensiSync,
                            ], 201);
                        } else {
                            return response()->json([
                                'message' => 'Pelaksanaan kegiatan gagal diupdate',

                            ], 401);
                        }
                    }
                } else {
                    return response()->json([
                        'message' => 'Gagal Upload image',
                    ], 500);
                }
            }
        } catch (\Throwable $e) {
            return response()->json([
                'message' => 'Terjadi kesalahan saat menambahkan data Kegiatan',
                'error' => $e->getMessage()
            ], 500);
        }
    }

    /**
     * Sinkronisasi otomatis Clock-In & Clock-Out kunjungan Teknisi ke sistem Absensi Loewix.
     * Non-blocking (timeout <= 2 detik & try/catch penuh) agar tidak mengganggu transaksi aplikasi Teknisi.
     */
    private function syncAbsensiLoewix(
        string $tipeAbsen,
        $teknisiId,
        ?Kegiatan $kegiatan,
        $lat,
        $lon,
        Carbon $dateTime,
        ?string $imageFilename = null
    ): ?array {
        try {
            $teknisi = Teknisi::find($teknisiId);
            if (!$teknisi) {
                return null;
            }

            $nikTrim = trim((string) ($teknisi->nik ?? ''));
            $isTestAccount = in_array($nikTrim, ['999001', '999002'], true)
                || stripos((string) ($teknisi->nama ?? ''), 'testing') !== false;

            $activeFrom = trim((string) env('ABSENSI_FIELD_SYNC_START_DATE', '2027-01-01'));
            if (!$isTestAccount && $activeFrom !== '' && $dateTime->toDateString() < $activeFrom) {
                return null;
            }

            $customerNama = '';
            $alamat = '';
            if ($kegiatan) {
                $cust = $kegiatan->customer;
                if ($cust) {
                    $customerNama = (string) ($cust->nama ?? '');
                    $alamatParts = array_filter([
                        trim((string) ($cust->alamat ?? '')),
                        trim((string) ($cust->kota ?? '')),
                    ]);
                    $alamat = implode(', ', $alamatParts);
                }
            }

            $hasRemainingToday = false;
            if ($tipeAbsen === 'pulang') {
                $currentKegiatanId = $kegiatan ? $kegiatan->id : 0;
                $todayStr = $dateTime->toDateString();
                $hasRemainingToday = TimKegiatan::where('teknisi_id', $teknisiId)
                    ->where('kegiatan_id', '!=', $currentKegiatanId)
                    ->whereHas('kegiatan', function ($q) use ($todayStr) {
                        $q->whereDate('jadwal', $todayStr)
                          ->where(function ($sq) {
                              $sq->whereIn('status', ['dijadwalkan', 'berjalan'])
                                 ->orWhere(function ($lq) {
                                     $lq->where('status', 'Lanjutan')->where('approval', 'yes');
                                 });
                          });
                    })
                    ->exists();
            }

            $localPhotoPath = '';
            if (!empty($imageFilename)) {
                $candidatePath = storage_path('app/public/image/' . basename($imageFilename));
                if (@is_file($candidatePath)) {
                    $localPhotoPath = $candidatePath;
                }
            }

            $secret = '';
            $localSecretFile = storage_path('app/.absensi_field_sync_secret');
            if (@is_file($localSecretFile) && @is_readable($localSecretFile)) {
                $secret = trim((string) @file_get_contents($localSecretFile));
            }
            if ($secret === '') {
                $secret = trim((string) env('ABSENSI_FIELD_SYNC_SECRET', ''));
            }

            $payload = [
                'source' => 'teknisi',
                'tipe_absen' => $tipeAbsen,
                'nik' => trim((string) ($teknisi->nik ?? '')),
                'nama' => trim((string) ($teknisi->nama ?? '')),
                'latitude' => is_numeric($lat) ? (float) $lat : null,
                'longitude' => is_numeric($lon) ? (float) $lon : null,
                'customer_nama' => $customerNama,
                'alamat' => $alamat,
                'kegiatan_kode' => $kegiatan ? (string) ($kegiatan->kode ?? '') : '',
                'timestamp' => $dateTime->format('Y-m-d H:i:s'),
                'has_remaining_task_today' => $hasRemainingToday,
                'local_photo_path' => $localPhotoPath,
            ];

            $url = env('ABSENSI_FIELD_SYNC_URL', 'http://127.0.0.1:8080/api/v1/integrations/field-attendance');
            $ch = curl_init($url);
            if ($ch === false) {
                return null;
            }

            $headers = ['Content-Type: application/json', 'Accept: application/json'];
            if ($secret !== '') {
                $headers[] = 'X-Integration-Secret: ' . $secret;
            }

            curl_setopt_array($ch, [
                CURLOPT_POST => true,
                CURLOPT_RETURNTRANSFER => true,
                CURLOPT_HTTPHEADER => $headers,
                CURLOPT_POSTFIELDS => json_encode($payload),
                CURLOPT_CONNECTTIMEOUT_MS => 800,
                CURLOPT_TIMEOUT_MS => 2000,
            ]);

            $rawResp = curl_exec($ch);
            curl_close($ch);

            if (is_string($rawResp) && $rawResp !== '') {
                $decoded = json_decode($rawResp, true);
                if (is_array($decoded) && isset($decoded['data']) && is_array($decoded['data'])) {
                    return $decoded['data'];
                }
            }
            return null;
        } catch (\Throwable $e) {
            \Log::warning('Absensi Loewix sync skipped: ' . $e->getMessage());
            return null;
        }
    }

    function generateRandomString($length = 10)
    {
        $characters = '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';
        $charactersLength = strlen($characters);
        $randomString = '';
        for ($i = 0; $i < $length; $i++) {
            $randomString .= $characters[random_int(0, $charactersLength - 1)];
        }
        return $randomString;
    }
}